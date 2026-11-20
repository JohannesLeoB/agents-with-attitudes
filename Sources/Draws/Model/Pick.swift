import CoreGraphics
import Foundation

public struct Pick: Sendable, Equatable {
    public var id: String
    public var polygon: [CGPoint]
    public init(id: String, polygon: [CGPoint]) { self.id = id; self.polygon = polygon }

    public func contains(_ p: CGPoint) -> Bool {
        var odd = false
        var j = polygon.count - 1
        for i in polygon.indices {
            let a = polygon[i], b = polygon[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { odd.toggle() }
            j = i
        }
        return odd
    }
}
