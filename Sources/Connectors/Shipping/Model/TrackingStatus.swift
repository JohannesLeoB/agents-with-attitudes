import Foundation

enum TrackingStatus: String, Codable, Sendable, CaseIterable, Equatable {
    case registered
    case inTransit
    case outForDelivery
    case delivered
    case exception
    case unknown

    var key: String { "shipping.status." + rawValue }
}
