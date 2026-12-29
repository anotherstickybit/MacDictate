import AppKit
import Carbon

struct Shortcut: Codable, Equatable {
  let key: UInt16
  let modifiers: UInt32
  static let standard = Shortcut(key: UInt16(kVK_ANSI_D), modifiers: UInt32(optionKey))
  static let names: [UInt16: String] = [
    0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B",
    12: "Q",
    13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6",
    23: "5",
    25: "9", 26: "7", 28: "8", 29: "0", 31: "O", 32: "U", 34: "I", 35: "P", 37: "L", 38: "J",
    40: "K",
    45: "N", 46: "M", 49: String(localized: "Space"), 122: "F1", 120: "F2", 99: "F3", 118: "F4",
    96: "F5", 97: "F6",
    98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
  ]
  private static let flags: [(NSEvent.ModifierFlags, Int, String)] = [
    (.control, controlKey, "⌃"), (.option, optionKey, "⌥"), (.shift, shiftKey, "⇧"),
    (.command, cmdKey, "⌘"),
  ]
  var label: String {
    Self.flags.filter { modifiers & UInt32($0.1) != 0 }.map { $0.2 }.joined()
      + (Self.names[key] ?? "?")
  }
  static var saved: Shortcut {
    guard let data = UserDefaults.standard.data(forKey: "shortcut"),
      let value = try? JSONDecoder().decode(Self.self, from: data), names[value.key] != nil
    else { return standard }
    return value
  }
  static func from(_ event: NSEvent) -> Shortcut? {
    guard names[event.keyCode] != nil,
      !event.modifierFlags.intersection([.command, .option, .control]).isEmpty
    else { return nil }
    let mask = flags.filter { event.modifierFlags.contains($0.0) }.reduce(UInt32(0)) {
      $0 | UInt32($1.1)
    }
    return Shortcut(key: event.keyCode, modifiers: mask)
  }
}

final class ShortcutManager {
  private var registration: EventHotKeyRef?
  private(set) var current = Shortcut.saved
  var active: Bool { registration != nil }
  private var serial: UInt32 = 0

  @discardableResult
  func register(_ value: Shortcut) -> Bool {
    if active && current == value { return true }
    var next: EventHotKeyRef?
    serial &+= 1
    let status = RegisterEventHotKey(
      UInt32(value.key), value.modifiers,
      EventHotKeyID(signature: 0x4D44_4943, id: serial), GetApplicationEventTarget(), 0, &next)
    guard status == noErr, let next else { return false }
    if let registration { UnregisterEventHotKey(registration) }
    registration = next
    current = value
    UserDefaults.standard.set(try? JSONEncoder().encode(value), forKey: "shortcut")
    return true
  }

  func choose() {
    let alert = NSAlert()
    alert.messageText = String(localized: "Dictation Shortcut")
    alert.informativeText =
      String(
        localized:
          "Press a letter, number, Space, or F1–F12 together with ⌃, ⌥, or ⌘. You can also add ⇧.")
    let label = NSTextField(labelWithString: current.label)
    label.frame = NSRect(x: 0, y: 0, width: 300, height: 32)
    label.alignment = .center
    label.font = .systemFont(ofSize: 21, weight: .medium)
    alert.accessoryView = label
    alert.addButton(withTitle: String(localized: "Save"))
    alert.addButton(withTitle: String(localized: "Cancel"))
    alert.addButton(withTitle: String(localized: "Restore ⌥D"))
    var candidate = current
    NSApp.activate(ignoringOtherApps: true)
    let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
      if [kVK_Escape, kVK_Return, kVK_Tab].contains(Int(event.keyCode)) { return event }
      guard let shortcut = Shortcut.from(event),
        !(shortcut.key == kVK_ANSI_V && shortcut.modifiers == cmdKey)
      else {
        NSSound.beep()
        return nil
      }
      candidate = shortcut
      label.stringValue = shortcut.label
      return nil
    }
    defer { if let monitor { NSEvent.removeMonitor(monitor) } }
    while true {
      let response = alert.runModal()
      if response == .alertThirdButtonReturn {
        candidate = .standard
      } else if response != .alertFirstButtonReturn {
        return
      }
      if register(candidate) { return }
      alert.messageText = String(format: String(localized: "Could not assign %@"), candidate.label)
      alert.informativeText = String(
        localized: "This shortcut may already be in use. Try another one.")
    }
  }
}
