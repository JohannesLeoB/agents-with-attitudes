import Foundation

public struct OfferConvention: Codable, Equatable, Sendable {
    public var incomingFolderKeyword: String
    public var outgoingFolderKeyword: String
    public var purchaseOrderFolderKeyword: String
    public var invoiceFolderKeyword: String
    public var offerFolderKeyword: String
    public var orderFolderKeyword: String
    public var prefixes: [String: OfferDocumentType]
    public var documentNumberPattern: String
    var customerNumberPattern: String
    var versionPattern: String

    public init(incomingFolderKeyword: String, outgoingFolderKeyword: String, purchaseOrderFolderKeyword: String,
                invoiceFolderKeyword: String, offerFolderKeyword: String, orderFolderKeyword: String,
                prefixes: [String: OfferDocumentType], documentNumberPattern: String,
                customerNumberPattern: String, versionPattern: String) {
        self.incomingFolderKeyword = incomingFolderKeyword
        self.outgoingFolderKeyword = outgoingFolderKeyword
        self.purchaseOrderFolderKeyword = purchaseOrderFolderKeyword
        self.invoiceFolderKeyword = invoiceFolderKeyword
        self.offerFolderKeyword = offerFolderKeyword
        self.orderFolderKeyword = orderFolderKeyword
        self.prefixes = prefixes
        self.documentNumberPattern = documentNumberPattern
        self.customerNumberPattern = customerNumberPattern
        self.versionPattern = versionPattern
    }
}
