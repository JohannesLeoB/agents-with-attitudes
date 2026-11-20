import AppKit
import Design
import Shell
import SwiftUI

public struct Glyph: View {
    let path: IconPath
    let size: Double
    let stroke: Double

    public init(_ glyph: Icon, size: Double = Tokens.Size.icon, stroke: Double = Tokens.Size.iconStroke) {
        self.init(path: glyph.path, size: size, stroke: stroke)
    }

    public init(path: IconPath, size: Double = Tokens.Size.icon, stroke: Double = Tokens.Size.iconStroke) {
        self.path = path
        self.size = size
        self.stroke = stroke
    }

    public var body: some View {
        GlyphOutline(icon: path)
            .stroke(style: StrokeStyle(lineWidth: CGFloat(stroke * size / Tokens.Size.iconBox), lineCap: .round, lineJoin: .round))
            .frame(width: CGFloat(size), height: CGFloat(size))
    }
}

extension Glyph {
    public static func small(_ glyph: Icon) -> Glyph {
        Glyph(glyph, size: Tokens.Size.iconSmall, stroke: Tokens.Size.iconSmallStroke)
    }

    public static func tiny(_ glyph: Icon) -> Glyph {
        Glyph(glyph, size: Tokens.Size.iconTiny, stroke: Tokens.Size.iconTinyStroke)
    }
}

public struct GlyphOutline: Shape {
    let icon: IconPath

    public init(icon: IconPath) {
        self.icon = icon
    }

    public func path(in rect: CGRect) -> Path {
        let scale = rect.width / CGFloat(Tokens.Size.iconBox)
        func point(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: rect.minX + CGFloat(x) * scale, y: rect.minY + CGFloat(y) * scale)
        }
        var outline = Path()
        for segment in icon.segments {
            switch segment {
            case .move(let x, let y): outline.move(to: point(x, y))
            case .line(let x, let y): outline.addLine(to: point(x, y))
            case .cubic(let c1x, let c1y, let c2x, let c2y, let x, let y):
                outline.addCurve(to: point(x, y), control1: point(c1x, c1y), control2: point(c2x, c2y))
            case .close: outline.closeSubpath()
            }
        }
        return outline
    }
}
