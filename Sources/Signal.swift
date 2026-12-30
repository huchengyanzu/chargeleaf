import AppKit

extension PowerFlow.Phase {
    var signal: NSColor {
        switch self {
        case .drawing: return NSColor(srgbRed: 1.00, green: 0.20, blue: 0.23, alpha: 1)
        case .charging: return NSColor(srgbRed: 1.00, green: 0.81, blue: 0.01, alpha: 1)
        case .direct: return NSColor(srgbRed: 0.09, green: 0.77, blue: 0.36, alpha: 1)
        case .quiet, .unknown: return NSColor(white: 0.60, alpha: 1)
        }
    }
}

struct MenuSignal: Equatable {
    let phase: PowerFlow.Phase
    let temporary: Bool
    let warning: Bool

    func icon() -> NSImage? {
        let name = warning ? "exclamationmark.triangle.fill" : (temporary ? "bolt.fill" : "leaf.fill")
        guard let raw = NSImage(systemSymbolName: name, accessibilityDescription: nil),
              let glyph = raw.withSymbolConfiguration(.init(pointSize: 14, weight: .semibold))
        else { return nil }
        let color: NSColor = warning ? .systemOrange : phase.signal
        let size = NSSize(width: 20, height: 18)
        let image = NSImage(size: size, flipped: false) { bounds in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let scale = min(18 / glyph.size.width, 16 / glyph.size.height)
            let w = glyph.size.width * scale, h = glyph.size.height * scale
            let rect = NSRect(x: bounds.midX - w/2, y: bounds.midY - h/2, width:w, height:h)
            func paint(_ box: NSRect, _ tint: NSColor) {
                ctx.beginTransparencyLayer(auxiliaryInfo: nil)
                glyph.draw(in: box, from: .zero, operation: .sourceOver, fraction: 1)
                tint.setFill()
                bounds.fill(using: .sourceIn)
                ctx.endTransparencyLayer()
            }
            // A narrow rim keeps the yellow glyph legible against a light menu bar.
            for (dx,dy) in [(0.5,0.0),(-0.5,0.0),(0.0,0.5),(0.0,-0.5)] {
                paint(rect.offsetBy(dx: dx, dy: dy), NSColor.black.withAlphaComponent(0.22))
            }
            paint(rect, color)
            return true
        }
        image.isTemplate = false
        return image
    }
}
