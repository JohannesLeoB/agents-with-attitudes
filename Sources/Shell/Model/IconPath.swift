import Design
import Foundation

public struct IconPath: Equatable, Sendable {
    public enum Segment: Equatable, Sendable {
        case move(x: Double, y: Double)
        case line(x: Double, y: Double)
        case cubic(c1x: Double, c1y: Double, c2x: Double, c2y: Double, x: Double, y: Double)
        case close
    }

    public let segments: [Segment]

    init(segments: [Segment]) {
        self.segments = segments
    }

    public init(data: String) {
        segments = IconEngine.segments(data: data)
    }
}
