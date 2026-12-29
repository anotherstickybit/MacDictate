import AVFoundation
import AppKit
import Carbon
import ServiceManagement

final class Dictation: NSObject, NSApplicationDelegate, NSMenuDelegate {
  private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  private let menu = NSMenu()
  private let hud = HUD(frame: NSMakeRect(0, 0, 124, 38))
  private var recorder: Recorder?
  private var busy = false
  private var field: LiveField?
  private var timer: Timer?
  private let queue = DispatchQueue(label: "dictation.stream", qos: .userInitiated)
  private var decoder: StreamDecoder?
  private var streamError: Error?
  private let shortcuts = ShortcutManager()
  private var language = UserDefaults.standard.string(forKey: "language")
    .flatMap { languages[$0] == nil ? nil : $0 } ?? "ru"
  private var last = ""

  func applicationDidFinishLaunching(_ notification: Notification) {
    menu.delegate = self
    item.menu = menu
    updateIcon()
    var event = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, _, _ in
        DispatchQueue.main.async { controller.toggle() }
        return noErr
      }, 1, &event, nil, nil)
    shortcuts.register(shortcuts.current)
    if !UserDefaults.standard.bool(forKey: "welcomed") {
      UserDefaults.standard.set(true, forKey: "welcomed")
      let alert = NSAlert()
      alert.messageText = "Диктовка из строки меню"
      alert.informativeText =
        "Поставьте курсор в поле ввода. Нажмите \(shortcuts.current.label), продиктуйте текст и снова нажмите \(shortcuts.current.label).\n\nДля автоматической вставки разрешите MacDictate управление компьютером в разделе «Универсальный доступ». Текст появится во время речи. Не перемещайте курсор до остановки. Запись обрабатывается на Mac."
      alert.addButton(withTitle: "Настроить доступ")
      alert.addButton(withTitle: "Позже")
      NSApp.activate(ignoringOtherApps: true)
      if alert.runModal() == .alertFirstButtonReturn { access() }
    }
  }

  private func updateIcon() {
    let symbol = recorder != nil ? "stop.circle.fill" : busy ? "ellipsis.circle" : "waveform"
    item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "MacDictate")
    item.button?.contentTintColor = recorder == nil ? nil : .systemRed
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    func add(_ title: String, _ action: Selector?) -> NSMenuItem {
      let row = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
      row.target = self
      return row
    }
    let title = busy ? "Подождите…" : recorder == nil ? "Начать диктовку" : "Остановить и вставить"
    _ = add(
      title + (shortcuts.active ? "     " + shortcuts.current.label : ""),
      busy ? nil : #selector(toggle))
    let row = add("Язык · " + (languages[language] ?? "Русский"), nil)
    let list = NSMenu()
    for code in ["ru", "en", "uk"] {
      let option = list.addItem(
        withTitle: languages[code]!,
        action: recorder == nil && !busy ? #selector(selectLanguage(_:)) : nil, keyEquivalent: "")
      option.target = self
      option.representedObject = code
      option.state = code == language ? .on : .off
    }
    row.submenu = list
    let compatibility = add(
      "Вставлять фразами через ⌘V", recorder == nil && !busy ? #selector(toggleCompatibility) : nil)
    compatibility.state = UserDefaults.standard.bool(forKey: "pasteMode") ? .on : .off
    if !last.isEmpty { _ = add("Скопировать последний текст", #selector(copyLast)) }
    if !AXIsProcessTrusted() { _ = add("Разрешить автовставку…", #selector(access)) }
    menu.addItem(.separator())
    let idle = recorder == nil && !busy
    _ = add(
      shortcuts.active ? "Изменить сочетание клавиш…" : "Сочетание недоступно · Изменить…",
      idle ? #selector(changeShortcut) : nil)
    let login = SMAppService.mainApp.status
    let startup = add(
      login == .requiresApproval ? "Разрешить запуск при входе…" : "Запускать при входе",
      idle ? #selector(toggleLogin) : nil)
    startup.state = login == .enabled ? .on : login == .requiresApproval ? .mixed : .off
    menu.addItem(.separator())
    _ = add("Завершить MacDictate", #selector(quit))
  }

  @objc func changeShortcut() {
    busy = true
    defer { busy = false }
    shortcuts.choose()
  }

  @objc func toggleLogin() {
    let service = SMAppService.mainApp
    do {
      switch service.status {
      case .enabled: try service.unregister()
      case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
      default:
        try service.register()
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
      }
    } catch {
      message(
        "Не удалось изменить автозапуск. Убедитесь, что MacDictate находится в «Программах».\n"
          + error.localizedDescription)
    }
  }

  @objc func selectLanguage(_ sender: NSMenuItem) {
    guard let code = sender.representedObject as? String else { return }
    language = code
    UserDefaults.standard.set(code, forKey: "language")
  }

  @objc func toggleCompatibility() {
    let defaults = UserDefaults.standard
    defaults.set(!defaults.bool(forKey: "pasteMode"), forKey: "pasteMode")
  }

  @objc func quit() { NSApp.terminate(nil) }

  @objc func access() {
    _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    NSWorkspace.shared.open(
      URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
  }

  @objc func copyLast() {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(last, forType: .string)
  }

  private func message(_ text: String) {
    let alert = NSAlert()
    alert.messageText = text
    NSApp.activate(ignoringOtherApps: true)
    alert.runModal()
  }

  @objc func toggle() {
    guard !busy else { return }
    busy = true
    if let current = recorder {
      recorder = nil
      hud.wait()
      updateIcon()
      timer?.invalidate()
      do { process(try current.stop(), final: true) } catch { finish(.failure(error)) }
      return
    }
    guard AXIsProcessTrusted() else {
      busy = false
      let alert = NSAlert()
      alert.messageText = "MacDictate не получил доступ к вводу текста"
      alert.informativeText =
        "В разделе «Универсальный доступ» включите MacDictate. Если он уже включён, удалите старую запись кнопкой − и добавьте установленное приложение из «Программ» кнопкой +. Перезапустите MacDictate."
      alert.addButton(withTitle: "Открыть настройки")
      alert.addButton(withTitle: "Отмена")
      NSApp.activate(ignoringOtherApps: true)
      if alert.runModal() == .alertFirstButtonReturn { access() }
      return
    }
    guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier, pid != getpid()
    else {
      busy = false
      message("Выберите поле ввода и нажмите \(shortcuts.current.label).")
      return
    }
    updateIcon()
    AVCaptureDevice.requestAccess(for: .audio) { [self] allowed in
      DispatchQueue.main.async {
        guard allowed else {
          self.finish(
            .failure(
              Failure(
                message:
                  "Разрешите MacDictate доступ к микрофону в настройках конфиденциальности macOS."))
          )
          return
        }
        do {
          let current = Recorder()
          self.decoder = try StreamDecoder(
            language: self.language, resources: Bundle.main.resourceURL!)
          self.field = LiveField(pid: pid)
          self.streamError = nil
          try current.start()
          let timer = Timer(timeInterval: 0.18, repeats: true) { [weak self] _ in
            guard let self, let active = self.recorder else { return }
            self.process(active.drain(), final: false)
          }
          self.timer = timer
          RunLoop.main.add(timer, forMode: .common)
          self.recorder = current
          self.busy = false
          self.updateIcon()
          self.hud.show(current)
        } catch { self.finish(.failure(error)) }
      }
    }
  }

  private func process(_ samples: [Float], final: Bool) {
    guard let decoder else { return }
    queue.async {
      let result = Result { try decoder.push(samples, final: final) }
      let confirmed = decoder.confirmed
      DispatchQueue.main.async {
        guard self.decoder === decoder else { return }
        if final {
          self.finish(self.streamError.map { .failure($0) } ?? result)
          return
        }
        switch result {
        case .success(let text): _ = self.field?.update(text, confirmed: confirmed)
        case .failure(let error): self.streamError = error
        }
      }
    }
  }

  private func finish(_ result: Result<String, Error>) {
    hud.hide()
    busy = false
    decoder = nil
    updateIcon()
    defer { field = nil }
    do {
      let text = try result.get()
      let delivered = field?.update(text, confirmed: text) == true
      guard !text.isEmpty else {
        message("Речь не распознана")
        return
      }
      last = text
      if !delivered {
        copyLast()
        message(
          "\(field?.issue ?? "Не удалось подключиться к полю ввода.") Полный текст скопирован. Перед вставкой выделите уже введённую часть диктовки."
        )
      }
    } catch { message(error.localizedDescription) }
  }
}

let app = NSApplication.shared
let controller = Dictation()
app.delegate = controller
app.run()
