import Foundation

public enum OfferDocumentType: Int, Codable, CaseIterable, Sendable {
    case offer = 0
    case orderConfirmation = 1
    case depositInvoice = 2
    case finalInvoice = 3
    case incomingOffer = 4
    case purchaseOrder = 5
    case other = 99

    var labelKey: String {
        switch self {
        case .offer: "google.offer.type.offer"
        case .orderConfirmation: "google.offer.type.orderConfirmation"
        case .depositInvoice: "google.offer.type.depositInvoice"
        case .finalInvoice: "google.offer.type.finalInvoice"
        case .incomingOffer: "google.offer.type.incomingOffer"
        case .purchaseOrder: "google.offer.type.purchaseOrder"
        case .other: "google.offer.type.other"
        }
    }
}
