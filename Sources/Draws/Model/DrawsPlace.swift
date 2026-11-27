import Foundation

public struct DrawsPlace: Codable, Equatable, Sendable {
    public struct Laid: Codable, Equatable, Sendable {
        public var older: String
        public var newer: String
        public var olderPage: Int
        public var newerPage: Int
        public var scale: Double
        public var degrees: Double
        public var shiftX: Double
        public var shiftY: Double
        public var look: String
        public var curtain: Double
    }

    public struct Pose: Codable, Equatable, Sendable {
        public var scale: Double
        public var angle: Double
        public var x: Double
        public var y: Double

        public init(scale: Double, angle: Double, x: Double, y: Double) {
            self.scale = scale
            self.angle = angle
            self.x = x
            self.y = y
        }
    }

    public var project: String?
    public var work: String
    public var variant: String?
    public var editor: String
    public var boardPage: String?
    public var overlay: Laid?
    public var poses: [String: Pose]?
}

extension SheetOverlay.Look: Codable {}
