import AppKit
import Carbon

final class LiveField {
  private let element: AXUIElement?
  private let pid: pid_t
  private var expected: CFRange
  private var written = ""
  private var pasteOnly = false
  private(set) var issue: String?
  private var monitor: Any?
  deinit { if let monitor { NSEvent.removeMonitor(monitor) } }
  private func fail(_ reason: String) -> Bool {
    issue = reason
    return false
  }
  private let start: Int

  private static func focused(_ pid: pid_t) -> AXUIElement? {
    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return nil }
    var value: CFTypeRef?
    guard
      AXUIElementCopyAttributeValue(
        AXUIElementCreateApplication(pid), kAXFocusedUIElementAttribute as CFString, &value)
        == .success,
      let value, CFGetTypeID(value) == AXUIElementGetTypeID()
    else { return nil }
    return (value as! AXUIElement)
  }

  private static func selection(_ element: AXUIElement) -> CFRange? {
    var value: CFTypeRef?
    var range = CFRange()
    guard
      AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &value)
        == .success,
      let value, CFGetTypeID(value) == AXValueGetTypeID(),
      AXValueGetValue(value as! AXValue, .cfRange, &range), range.location >= 0
    else { return nil }
    return range
  }

  init?(pid: pid_t) {
    guard AXIsProcessTrusted(), pid != getpid() else { return nil }
    self.pid = pid
    element = Self.focused(pid)
    let range = element.flatMap(Self.selection)
    expected = range ?? CFRange()
    start = expected.location
    pasteOnly = range == nil || UserDefaults.standard.bool(forKey: "pasteMode")
    if let field = element {
      var role: CFTypeRef?
      AXUIElementCopyAttributeValue(field, kAXSubroleAttribute as CFString, &role)
      if role as? String == kAXSecureTextFieldSubrole {
        issue = "Ввод в поле пароля запрещён."
        return
      }
      var writable: DarwinBoolean = false
      if AXUIElementIsAttributeSettable(field, kAXSelectedTextAttribute as CFString, &writable)
        == .success && !writable.boolValue
      {
        pasteOnly = true
      }
    }
    let shortcut = Shortcut.saved
    monitor = NSEvent.addGlobalMonitorForEvents(matching: [
      .leftMouseDown, .rightMouseDown, .keyDown,
    ]) { [weak self] event in
      guard let self, self.pasteOnly else { return }
      if event.type == .keyDown
        && (Shortcut.from(event) == shortcut
          || event.cgEvent?.getIntegerValueField(.eventSourceUnixProcessID) == Int64(getpid()))
      {
        return
      }
      if event.type != .keyDown
        && event.locationInWindow.y >= (NSScreen.main?.visibleFrame.maxY ?? .infinity)
      {
        return
      }
      self.issue = "Ввод остановлен из-за щелчка мышью или нажатия клавиши."
    }
  }

  private func paste(_ confirmed: String) -> Bool {
    guard confirmed.hasPrefix(written) else {
      return fail("Изменилась уже вставленная часть фразы.")
    }
    let addition = String(confirmed.dropFirst(written.count))
    if addition.isEmpty { return true }
    guard
      let down = CGEvent(
        keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
      let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
    else { return fail("macOS не удалось отправить ⌘V.") }
    NSPasteboard.general.clearContents()
    guard NSPasteboard.general.setString(addition, forType: .string) else {
      return fail("Буфер обмена недоступен.")
    }
    for event in [down, up] {
      event.flags = .maskCommand
      event.postToPid(pid)
    }
    written = confirmed
    return true
  }

  func update(_ text: String, confirmed: String) -> Bool {
    guard issue == nil else { return false }
    if text == written { return true }
    guard AXIsProcessTrusted() else { return fail("Нет разрешения «Универсальный доступ».") }
    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else {
      return fail("Активное приложение сменилось.")
    }
    let focus = Self.focused(pid)
    if let element {
      guard let focus, CFEqual(focus, element) else { return fail("Активное поле изменилось.") }
    } else if let focus {
      var role: CFTypeRef?
      AXUIElementCopyAttributeValue(focus, kAXSubroleAttribute as CFString, &role)
      if role as? String == kAXSecureTextFieldSubrole {
        return fail("Ввод в поле пароля запрещён.")
      }
    }
    guard !pasteOnly, let element else { return paste(confirmed) }
    guard let actual = Self.selection(element), actual.location == expected.location,
      actual.length == expected.length
    else { return fail("Редактор изменил выделение или позицию курсора.") }
    let prefix = written.commonPrefix(with: text, options: .literal)
    let suffix = String(text.dropFirst(prefix.count))
    var range = CFRange(
      location: start + prefix.utf16.count, length: written.utf16.count - prefix.utf16.count)
    if range.length > 0 {
      var old: CFTypeRef?
      guard let axRange = AXValueCreate(.cfRange, &range),
        AXUIElementCopyParameterizedAttributeValue(
          element, kAXStringForRangeParameterizedAttribute as CFString, axRange, &old) == .success,
        old as? String == String(written.dropFirst(prefix.count)),
        AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, axRange)
          == .success
      else {
        return fail("Редактор не разрешил уточнить предыдущие слова.")
      }
    }
    let status = AXUIElementSetAttributeValue(
      element, kAXSelectedTextAttribute as CFString, suffix as CFString)
    if written.isEmpty && (status == .attributeUnsupported || status == .notImplemented) {
      pasteOnly = true
      return paste(confirmed)
    }
    guard status == .success else {
      return fail("Редактор отклонил изменение текста (AX \(status.rawValue)).")
    }
    written = text
    expected = CFRange(location: start + text.utf16.count, length: 0)
    if let after = Self.selection(element), after.location == range.location,
      after.length > 0, after.length == suffix.utf16.count,
      let cursor = AXValueCreate(.cfRange, &expected)
    {
      AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, cursor)
    }
    return true
  }
}
