import AppKit

for n in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let size = n * scale
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: CGFloat(size) / 512, y: CGFloat(size) / 512)
    NSGradient(
      starting: NSColor(srgbRed: 0.14, green: 0.19, blue: 0.25, alpha: 1),
      ending: NSColor(srgbRed: 0.03, green: 0.04, blue: 0.08, alpha: 1))!
      .draw(
        in: NSBezierPath(roundedRect: NSMakeRect(28, 28, 456, 456), xRadius: 104, yRadius: 104),
        angle: -90)
    NSColor(srgbRed: 0.4, green: 1, blue: 0.84, alpha: 1).setFill()
    for (i, height) in [72, 158, 264, 122, 202, 96, 52].enumerated() {
      let rect = NSMakeRect(CGFloat(109 + i * 44), 256 - CGFloat(height) / 2, 30, CGFloat(height))
      NSBezierPath(roundedRect: rect, xRadius: 15, yRadius: 15).fill()
    }
    image.unlockFocus()
    let file = ".build/AppIcon.iconset/icon_\(n)x\(n)" + (scale == 2 ? "@2x" : "") + ".png"
    let bitmap = NSBitmapImageRep(data: image.tiffRepresentation!)!
    try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
  }
}
