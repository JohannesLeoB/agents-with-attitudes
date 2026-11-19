import Foundation

public struct CartDraft: Codable, Sendable, Equatable {
    enum Source: String, Codable, Sendable { case catalog, stock }

    var label: String
    var articleNumber: String
    var quantity: Int
    var purchaseNet: Double?
    var saleNet: Double?
    var source: Source
    var recordID: String?

    init(label: String, articleNumber: String, quantity: Int = 1, purchaseNet: Double? = nil,
         saleNet: Double? = nil, source: Source, recordID: String? = nil) {
        self.label = label
        self.articleNumber = articleNumber
        self.quantity = quantity
        self.purchaseNet = purchaseNet
        self.saleNet = saleNet
        self.source = source
        self.recordID = recordID
    }
}
