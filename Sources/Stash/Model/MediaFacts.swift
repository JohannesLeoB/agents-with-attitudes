import Foundation

public struct MediaFacts: Equatable, Sendable {
    public static let coordinateDigits = 5

    public var width: Int?
    public var height: Int?
    public var captured: Date?
    public var latitude: Double?
    public var longitude: Double?
    public var pages: Int?
    public var duration: Double?

    public init(width: Int? = nil, height: Int? = nil, captured: Date? = nil, latitude: Double? = nil, longitude: Double? = nil,
                pages: Int? = nil, duration: Double? = nil) {
        self.width = width
        self.height = height
        self.captured = captured
        self.latitude = latitude
        self.longitude = longitude
        self.pages = pages
        self.duration = duration
    }

    public var hasLocation: Bool { latitude != nil && longitude != nil }
}
