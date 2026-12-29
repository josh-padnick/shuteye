import AppKit
import ShuteyeCore

/// Shuteye's mark: an eye that's shut, open, or wide awake, one for each mode.
enum EyeIcon {
    /// A template image, so it follows the light or dark appearance of whatever it's on.
    static func image(for mode: SleepMode) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            draw(mode, in: rect)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = mode.title
        return image
    }

    private static func draw(_ mode: SleepMode, in rect: NSRect) {
        let unit = min(rect.width, rect.height) / 18
        func point(_ x: Double, _ y: Double) -> NSPoint {
            NSPoint(x: rect.midX + x * unit, y: rect.midY + y * unit)
        }
        func disc(_ radius: Double) -> NSBezierPath {
            let origin = point(-radius, -radius)
            return NSBezierPath(ovalIn: NSRect(x: origin.x, y: origin.y, width: 2 * radius * unit, height: 2 * radius * unit))
        }
        NSColor.black.set()

        switch mode {
        case .normal:
            let lid = NSBezierPath()
            lid.move(to: point(-7.4, 1.8))
            lid.curve(to: point(7.4, 1.8), controlPoint1: point(-3.8, -3), controlPoint2: point(3.8, -3))
            // Lashes, spreading outward from the lid.
            for (x, y, dx, dy) in [(0.0, -1.8, 0.0, -2.8), (-4.0, -0.9, -1.4, -2.4), (4.0, -0.9, 1.4, -2.4)] {
                lid.move(to: point(x, y))
                lid.line(to: point(x + dx, y + dy))
            }
            stroke(lid, width: 1.6 * unit)
        case .awakeWhileOpen:
            stroke(outline(point), width: 1.5 * unit)
            disc(2.3).fill()
        case .awakeWhenClosed:
            let eye = outline(point)
            eye.fill()
            stroke(eye, width: 1.5 * unit)
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            disc(3.5).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            disc(1.9).fill()
        }
    }

    private static func outline(_ point: (Double, Double) -> NSPoint) -> NSBezierPath {
        let eye = NSBezierPath()
        eye.move(to: point(-7.8, 0))
        eye.curve(to: point(7.8, 0), controlPoint1: point(-4, 6.6), controlPoint2: point(4, 6.6))
        eye.curve(to: point(-7.8, 0), controlPoint1: point(4, -6.6), controlPoint2: point(-4, -6.6))
        eye.close()
        return eye
    }

    private static func stroke(_ path: NSBezierPath, width: Double) {
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }
}
