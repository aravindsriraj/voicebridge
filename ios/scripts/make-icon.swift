// Draws the 1024×1024 app icon: ink field, marigold voice bar, three lines of "speech".
// Usage: swift ios/scripts/make-icon.swift ios/Voicebridge/Assets.xcassets/AppIcon.appiconset/icon-1024.png
import AppKit

let size = 1024.0
let out = CommandLine.arguments[1]
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
func color(_ hex: UInt32) -> NSColor {
    NSColor(deviceRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}
// Ink background (iOS applies the rounded mask itself).
color(0x1B2340).setFill()
NSRect(x: 0, y: 0, width: size, height: size).fill()
// Marigold voice bar.
color(0xF5A524).setFill()
NSBezierPath(roundedRect: NSRect(x: 250, y: 300, width: 72, height: 424), xRadius: 36, yRadius: 36).fill()
// Three lines of speech, decreasing length.
color(0xE8ECF5).setFill()
for (i, w) in [452.0, 380.0, 260.0].enumerated() {
    let y = 640.0 - Double(i) * 150
    NSBezierPath(roundedRect: NSRect(x: 382, y: y, width: w, height: 64), xRadius: 32, yRadius: 32).fill()
}
NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
