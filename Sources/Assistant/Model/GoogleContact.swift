import Foundation

public struct GoogleContact: Sendable, Equatable {
    let displayName: String
    let organization: String?
    let email: String?
    let phone: String?

    public init(displayName: String, organization: String? = nil, email: String? = nil, phone: String? = nil) {
        self.displayName = displayName
        self.organization = organization
        self.email = email
        self.phone = phone
    }
}
