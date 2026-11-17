import Foundation

public protocol ProposalPort: Sendable {
    func perform(_ proposal: Proposal) async -> ProposalOutcome
}

public struct TimeChoice: Sendable, Equatable {
    public let id: Int
    public let name: String
    public let customerID: Int?

    public init(id: Int, name: String, customerID: Int? = nil) {
        self.id = id
        self.name = name
        self.customerID = customerID
    }
}

public struct TimeChoices: Sendable, Equatable {
    public let customers: [TimeChoice]
    public let projects: [TimeChoice]
    public let services: [TimeChoice]

    public init(customers: [TimeChoice], projects: [TimeChoice], services: [TimeChoice]) {
        self.customers = customers
        self.projects = projects
        self.services = services
    }
}

public protocol TimeBookingPort: Sendable {
    func choices() async throws -> TimeChoices
    func book(_ entry: TimeEntryDraft) async throws -> String
}

public protocol OfferDraftPort: Sendable {
    func save(_ draft: OfferDraft) async throws -> String
}

@MainActor
public protocol ConversationCardsPort: AnyObject, Sendable {
    func blocks(in conversation: UUID) -> [ContentBlock]
}
