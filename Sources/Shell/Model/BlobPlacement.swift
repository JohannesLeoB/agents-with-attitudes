import Design
import Foundation

public enum BlobEdge: String, Sendable, Codable {
    case top
    case leading
    case trailing
}

public struct BlobPlacement: Sendable, Codable, Equatable {
    public var edge: BlobEdge
    var offset: Double

    init(edge: BlobEdge, offset: Double) {
        self.edge = edge
        self.offset = offset
    }

    static func home(measure m: Measure) -> BlobPlacement {
        BlobPlacement(edge: .top, offset: m.edge)
    }

    var isDocked: Bool { edge == .leading || edge == .trailing }

    var normalized: BlobPlacement {
        isDocked ? self : BlobPlacement(edge: .top, offset: offset)
    }

    func origin(window: PlaneSize, measure m: Measure) -> PlanePoint {
        func clamp(_ value: Double) -> Double { min(window.height - m.blobHeight - m.edge, max(m.strip, value)) }
        switch edge {
        case .top:
            return PlanePoint(x: m.edge, y: m.edge)
        case .leading:
            return PlanePoint(x: 0, y: clamp(offset))
        case .trailing:
            return PlanePoint(x: window.width - m.blobDockDistance, y: clamp(offset))
        }
    }

    static func settle(dropAt center: PlanePoint, velocity: PlanePoint, window: PlaneSize, measure m: Measure) -> BlobPlacement {
        let rate = Tokens.Motion.deceleration
        let projection = rate / (1 - rate) / 1000
        let x = center.x - m.blobWidth / 2 + velocity.x * projection
        let y = center.y - m.blobHeight / 2 + velocity.y * projection
        let near = hypot(x - m.edge, y - m.edge) < Tokens.Size.blobHomeRadius
        if y < m.strip || near { return home(measure: m) }
        let edge: BlobEdge = x + m.blobWidth / 2 < window.width / 2 ? .leading : .trailing
        return BlobPlacement(edge: edge, offset: min(window.height - m.blobHeight - m.edge, max(m.strip, y)))
    }

    func opensUpward(window: PlaneSize, measure m: Measure) -> Bool {
        origin(window: window, measure: m).y + m.blobHeight / 2 > window.height / 2
    }

    public func menuRoom(window: PlaneSize, measure m: Measure) -> Double {
        let y = origin(window: window, measure: m).y
        let room = opensUpward(window: window, measure: m) ? y - m.edge : window.height - m.edge - y - m.blobHeight
        return max(Tokens.Size.blobMenuMinHeight, room - Tokens.Size.menuEdge)
    }

    public func panelRoom(window: PlaneSize, measure m: Measure) -> Double {
        let deck = opensUpward(window: window, measure: m) ? 0 : Tokens.Size.headerHeight + Tokens.Spacing.step8
        return max(Tokens.Size.blobMenuMinHeight, menuRoom(window: window, measure: m) - deck)
    }

    static func awakeWidth(label: Double) -> Double {
        let need = (Tokens.Size.capsuleMarkInset + Tokens.Size.symbolSize + Tokens.Size.menuRowGap + label + Tokens.Size.blobLabelPadding).rounded(.up)
        return need <= Tokens.Size.blobAwakeWidth ? Tokens.Size.blobAwakeWidth : Tokens.Size.blobPanelWidth
    }
}
