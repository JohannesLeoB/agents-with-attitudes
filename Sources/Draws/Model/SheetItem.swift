import CoreGraphics
import Foundation

public enum SheetItem: Sendable {
    case line(CGPoint, CGPoint, width: Double, color: String)
    case rect(CGRect, fill: String?, stroke: String?, width: Double)
    case polygon([CGPoint], fill: String?, stroke: String?, width: Double)
    case text(String, at: CGPoint, size: Double, anchor: TextAnchor, weight: Int, color: String, rotation: Double)
    case raw(DrawingItem)

    var item: DrawingItem {
        switch self {
        case let .raw(item): return item
        case let .line(a, b, width, color): return .line(a, b, Paint(stroke: color, width: width))
        case let .rect(r, fill, stroke, width): return .rect(r, Paint(fill: fill, stroke: stroke, width: width))
        case let .polygon(points, fill, stroke, width): return .polygon(points, Paint(fill: fill, stroke: stroke, width: width))
        case let .text(text, at, size, anchor, weight, color, rotation):
            return .text(Run(text, origin: at, size: size, weight: weight, color: color, anchor: anchor, rotation: rotation))
        }
    }
}
