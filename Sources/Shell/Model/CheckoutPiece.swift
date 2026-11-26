import Foundation

public struct CheckoutPiece: Hashable, Sendable {
    public let picture: URL?
    public let roles: [String: String]
    public let origin: String
    public let reference: String
    public let quantity: Int?

    public init(picture: URL?, roles: [String: String], origin: String, reference: String, quantity: Int? = nil) {
        self.picture = picture
        self.roles = roles
        self.origin = origin
        self.reference = reference
        self.quantity = quantity
    }

    public func meets(_ need: CheckoutNeed) -> Bool {
        switch need {
        case .picture: picture != nil
        }
    }
}
