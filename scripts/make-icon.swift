// Renders the Shuteye app icon into an .iconset folder for `iconutil`.
// Usage: swift scripts/make-icon.swift <output.iconset>
import AppKit

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: make-icon.swift <output.iconset>\n".utf8))
    exit(2)
}
let outputURL = URL(fileURLWithPath: arguments[1])
try FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

/// Draws the icon on a 1024-point canvas: a shut eye at night, its lid lit like the last of dusk.
func drawIcon() {
    // macOS icon grid: an 824pt rounded square centered on the 1024pt canvas.
    let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x000000, 0.35)
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.shadowBlurRadius = 28
    shadow.set()
    color(0x141A33).setFill()
    tilePath.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    tilePath.addClip()
    // The same twilight as Brightside's icon, a little later in the evening.
    NSGradient(colors: [color(0x10152F), color(0x1F2350), color(0x3D2F5C)], atLocations: [0, 0.6, 1], colorSpace: .sRGB)!
        .draw(in: tile, angle: -90)

    // Warm halo behind the lid.
    let glowCenter = NSPoint(x: 512, y: 470)
    NSGradient(colors: [color(0xFFB938, 0.38), color(0xFF8A2A, 0.13), color(0xFF8A2A, 0)], atLocations: [0, 0.45, 1], colorSpace: .sRGB)!
        .draw(fromCenter: glowCenter, radius: 0, toCenter: glowCenter, radius: 400, options: [])

    let lid = NSBezierPath()
    lid.move(to: NSPoint(x: 232, y: 600))
    lid.curve(to: NSPoint(x: 792, y: 600), controlPoint1: NSPoint(x: 368, y: 418), controlPoint2: NSPoint(x: 656, y: 418))
    // Lashes, spreading outward from the lid. They start just below its center line, so their
    // round ends stay hidden inside it.
    for (x, y, dx, dy) in [(512.0, 455.0, 0.0, -104.0), (361.0, 485.0, -45.0, -84.0), (663.0, 485.0, 45.0, -84.0)] {
        lid.move(to: NSPoint(x: x, y: y))
        lid.line(to: NSPoint(x: x + dx, y: y + dy))
    }
    lid.lineWidth = 58
    lid.lineCapStyle = .round

    NSGraphicsContext.saveGraphicsState()
    let glow = NSShadow()
    glow.shadowColor = color(0xFFB13B, 0.6)
    glow.shadowBlurRadius = 50
    glow.set()
    color(0xFFB13B).setStroke()
    lid.stroke()
    NSGraphicsContext.restoreGraphicsState()

    // Fill the strokes with a gradient by clipping to their outline.
    let context = NSGraphicsContext.current!.cgContext
    context.saveGState()
    context.addPath(lid.cgPath)
    context.setLineWidth(lid.lineWidth)
    context.setLineCap(.round)
    context.replacePathWithStrokedPath()
    context.clip()
    NSGradient(colors: [color(0xFFF3C4), color(0xFFD45C), color(0xFF9F2E)], atLocations: [0, 0.45, 1], colorSpace: .sRGB)!
        .draw(in: NSRect(x: 200, y: 320, width: 624, height: 312), angle: -90)
    context.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
}

let sizes: [(name: String, pixels: Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32),
    ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256),
    ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]

for (name, pixels) in sizes {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    rep.size = NSSize(width: 1024, height: 1024)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    drawIcon()
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using: .png, properties: [:])!.write(to: outputURL.appendingPathComponent("\(name).png"))
}
