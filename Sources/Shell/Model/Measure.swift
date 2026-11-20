import Design
import Foundation

public struct Measure: Sendable, Equatable {
    public let edge: Double
    public let gutter: Double
    public let strip: Double
    let laneRestWidth: Double
    public let foldedWidth: Double
    public let foldThreshold: Double
    public let minimum: [Double]
    public let blobWidth: Double
    public let blobHeight: Double
    let blobDockDistance: Double
    let blobPanelWidth: Double

    public init() {
        edge = Tokens.Size.edge
        gutter = Tokens.Size.gutter
        strip = Tokens.Size.edge + Tokens.Size.blobHeight + Tokens.Size.gutter
        laneRestWidth = Tokens.Size.laneRestWidth
        foldedWidth = Tokens.Size.foldedWidth
        foldThreshold = Tokens.Size.foldThreshold
        minimum = [Tokens.Size.laneMinimumLeft, Tokens.Size.middleMinimumWidth, Tokens.Size.laneMinimumRight]
        blobWidth = Tokens.Size.blobWidth
        blobHeight = Tokens.Size.blobHeight
        blobDockDistance = Tokens.Size.blobDockDistance
        blobPanelWidth = Tokens.Size.blobPanelWidth
    }

    public func windowMin(screen: PlaneSize) -> PlaneSize {
        let width = 2 * edge + 2 * gutter + minimum.reduce(0, +)
        guard screen.width > 0, screen.height > 0 else { return PlaneSize(width: width, height: width) }
        return PlaneSize(width: width, height: (width * screen.height / screen.width).rounded(.up))
    }

    public func lefts(_ widths: LaneWidths) -> [Double] {
        [edge, edge + widths.leading + gutter, edge + widths.leading + widths.center + 2 * gutter]
    }

    public func lane(at x: Double, _ widths: LaneWidths) -> LaneKind {
        let lefts = lefts(widths)
        return LaneKind.allCases.last { x >= lefts[$0.index] } ?? .leading
    }

    public func laneHeight(_ window: PlaneSize) -> Double {
        window.height - strip - edge
    }
}
