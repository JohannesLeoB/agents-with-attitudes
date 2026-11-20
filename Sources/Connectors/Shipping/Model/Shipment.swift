import Foundation

public struct Shipment: Codable, Sendable, Equatable, Identifiable {
    var trackingNumber: String
    var carrier: Carrier
    var label: String
    var status: TrackingStatus
    var statusText: String?
    var projectNumber: String?

    public var id: String { trackingNumber }

    init(
        trackingNumber: String, carrier: Carrier, label: String, status: TrackingStatus = .unknown,
        statusText: String? = nil, projectNumber: String? = nil
    ) {
        self.trackingNumber = trackingNumber
        self.carrier = carrier
        self.label = label
        self.status = status
        self.statusText = statusText
        self.projectNumber = projectNumber
    }
}
