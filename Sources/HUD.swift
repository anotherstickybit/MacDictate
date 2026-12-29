import AppKit

final class HUD: NSView {
  private let panel = NSPanel(
    contentRect: NSMakeRect(0, 0, 124, 38), styleMask: [.borderless, .nonactivatingPanel],
    backing: .buffered, defer: false)
  private var timer: Timer?
  private var levels = [CGFloat](repeating: 0, count: 11)
  private var seconds = 0
  private var processing = false

  func show(_ recorder: Recorder) {
    processing = false
    seconds = 0
    levels = levels.map { _ in 0 }
    panel.contentView = self
    panel.backgroundColor = .clear
    panel.isOpaque = false
    panel.ignoresMouseEvents = true
    panel.level = .floating
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    let screen =
      NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    if let rect = screen?.visibleFrame {
      panel.setFrameOrigin(NSPoint(x: rect.midX - 62, y: rect.minY + 24))
    }
    panel.orderFrontRegardless()
    timer = Timer(timeInterval: 0.06, repeats: true) { [weak self, weak recorder] _ in
      guard let self else { return }
      self.seconds = recorder?.duration ?? self.seconds
      self.levels.removeFirst()
      self.levels.append(CGFloat(recorder?.meter ?? 0))
      self.needsDisplay = true
    }
    RunLoop.main.add(timer!, forMode: .common)
  }

  func wait() { processing = true }
  func hide() {
    timer?.invalidate()
    panel.orderOut(nil)
  }

  override func draw(_ dirtyRect: NSRect) {
    NSColor(white: 0.075, alpha: 0.94).setFill()
    NSBezierPath(roundedRect: bounds, xRadius: 19, yRadius: 19).fill()
    let t = Date.timeIntervalSinceReferenceDate
    for (i, value) in levels.enumerated() {
      let wave = CGFloat(1 + sin(t * 8 - Double(i) * 0.7))
      let h = processing ? 4 + wave * 6 : 3 + value * 17 + wave * 1.5
      (processing ? NSColor.white : NSColor.systemMint).setFill()
      NSBezierPath(
        roundedRect: NSMakeRect(15 + CGFloat(i) * 5, 19 - h / 2, 3, h), xRadius: 1.5, yRadius: 1.5
      ).fill()
    }
    let label = processing ? "•••" : String(format: "%02d:%02d", seconds / 60, seconds % 60)
    label.draw(
      at: NSPoint(x: processing ? 84 : 75, y: 11),
      withAttributes: [
        .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
        .foregroundColor: NSColor.white,
      ])
  }
}
