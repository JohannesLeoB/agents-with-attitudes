import Foundation

public struct OfferListing: Sendable, Equatable {
    public struct Offer: Sendable, Equatable {
        public let file: DriveEntry
        public let typeKey: String
        public let documentNumber: String?

        public init(file: DriveEntry, typeKey: String, documentNumber: String? = nil) {
            self.file = file
            self.typeKey = typeKey
            self.documentNumber = documentNumber
        }
    }

    public let outgoing: [Offer]
    let incoming: [Offer]

    public init(outgoing: [Offer] = [], incoming: [Offer] = []) {
        self.outgoing = outgoing
        self.incoming = incoming
    }
}
