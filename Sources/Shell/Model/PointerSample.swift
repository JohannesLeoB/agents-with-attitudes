import Foundation

public struct PointerSample: Equatable, Sendable {
    public let point: PlanePoint
    public let time: Double

    public init(point: PlanePoint, time: Double) {
        self.point = point
        self.time = time
    }
}
