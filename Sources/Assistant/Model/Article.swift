import Foundation

public struct Article: Sendable, Equatable {
    public let id: String
    let articleNumber: String
    public let manufacturer: String?
    let summary: String?
    let purchaseNet: Double?
    let saleNet: Double?

    public init(id: String, articleNumber: String, manufacturer: String? = nil, summary: String? = nil,
                purchaseNet: Double? = nil, saleNet: Double? = nil) {
        self.id = id
        self.articleNumber = articleNumber
        self.manufacturer = manufacturer
        self.summary = summary
        self.purchaseNet = purchaseNet
        self.saleNet = saleNet
    }

    public var label: String { summary ?? articleNumber }
}
