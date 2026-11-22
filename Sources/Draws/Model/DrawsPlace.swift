import Foundation

/// Where the user left Draws: the open work, variant, editor, board page and a laid plan comparison.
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

    public var project: String?
    public var work: String
    public var variant: String?
    public var editor: String
    public var boardPage: String?
    public var overlay: Laid?
}

extension SheetOverlay.Look: Codable {}
