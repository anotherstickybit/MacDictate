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
        issue = String(localized: "Dictation is unavailable in password fields.")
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
      self.issue = String(localized: "Typing or clicking stopped text entry.")
    }
  }

  private func paste(_ confirmed: String) -> Bool {
    guard confirmed.hasPrefix(written) else {
      return fail(String(localized: "The previously pasted text changed."))
    }
    let addition = String(confirmed.dropFirst(written.count))
    if addition.isEmpty { return true }
    guard
      let down = CGEvent(
        keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
      let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
    else { return fail(String(localized: "macOS could not send ⌘V.")) }
    NSPasteboard.general.clearContents()
    guard NSPasteboard.general.setString(addition, forType: .string) else {
      return fail(String(localized: "The clipboard is unavailable."))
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
    guard AXIsProcessTrusted() else {
      return fail(String(localized: "Accessibility access is required."))
    }
    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else {
      return fail(String(localized: "The active app changed."))
    }
    let focus = Self.focused(pid)
    if let element {
      guard let focus, CFEqual(focus, element) else {
        return fail(String(localized: "The active text field changed."))
      }
    } else if let focus {
      var role: CFTypeRef?
      AXUIElementCopyAttributeValue(focus, kAXSubroleAttribute as CFString, &role)
      if role as? String == kAXSecureTextFieldSubrole {
        return fail(String(localized: "Dictation is unavailable in password fields."))
      }
    }
    guard !pasteOnly, let element else { return paste(confirmed) }
    guard let actual = Self.selection(element), actual.location == expected.location,
      actual.length == expected.length
    else { return fail(String(localized: "The editor moved the cursor or changed the selection.")) }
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
        return fail(String(localized: "The editor could not update the previous words."))
      }
    }
    let status = AXUIElementSetAttributeValue(
      element, kAXSelectedTextAttribute as CFString, suffix as CFString)
    if written.isEmpty && (status == .attributeUnsupported || status == .notImplemented) {
      pasteOnly = true
      return paste(confirmed)
    }
    guard status == .success else {
      return fail(
        String(
          format: String(localized: "The editor rejected the text change (AX %d)."), status.rawValue
        ))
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
