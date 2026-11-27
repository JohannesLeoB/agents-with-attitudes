import Foundation

public enum ProposalState: String, Codable, Sendable {
    case pending, done, cancelled, failed
}

public enum ProposalOutcome: Sendable, Equatable {
    case done(String)
    case failed(String)
}

public struct Proposal: Codable, Sendable, Equatable, Identifiable {
    public enum Action: Codable, Sendable, Equatable {
        case projectChange(ProjectChange)
        case cartItem(CartPlacement)
        case timeEntry(TimeEntryDraft)
        case offerDraft(OfferDraft)
        case mailDraft(MailDraft)
        case formFill(FormFill)
        case shippingLabel(ShippingLabel)
        case contact(ContactDraft)
        case event(AppointmentDraft)
        case taskChange(ClickUpChangeDraft)
    }

    public var id: UUID
    public var action: Action
    public var title: String
    public var detail: String?
    public var state: ProposalState
    public var outcome: String?

    init(id: UUID = UUID(), action: Action, title: String, detail: String? = nil, state: ProposalState = .pending,
         outcome: String? = nil) {
        self.id = id
        self.action = action
        self.title = title
        self.detail = detail.flatMap { $0.isEmpty ? nil : $0 }
        self.state = state
        self.outcome = outcome
    }

    public var confirmable: Bool {
        if case .shippingLabel = action { return false }
        return true
    }
}

public struct ProjectChange: Codable, Sendable, Equatable {
    public var project: String
    public var projectName: String
    public var phase: String?
    public var fields: [String: String]
    public var note: String?
}

public struct CartPlacement: Codable, Sendable, Equatable {
    public var project: String
    public var projectName: String
    public var place: String
    public var position: Int
    public var name: String
    public var quantity: Int
}

public struct TimeEntryDraft: Codable, Sendable, Equatable {
    public var customerID: Int
    public var projectID: Int?
    public var serviceID: Int
    public var start: Date
    public var end: Date
    public var text: String?
    public var billable: Bool

    public init(customerID: Int, projectID: Int?, serviceID: Int, start: Date, end: Date, text: String?, billable: Bool) {
        self.customerID = customerID
        self.projectID = projectID
        self.serviceID = serviceID
        self.start = start
        self.end = end
        self.text = text
        self.billable = billable
    }
}

public struct OfferPosition: Codable, Sendable, Equatable {
    public var label: String
    public var amountNet: Double
}

public struct OfferDraft: Codable, Sendable, Equatable {
    public var customer: String
    public var title: String
    public var positions: [OfferPosition]

    public var totalNet: Double { positions.reduce(0) { $0 + $1.amountNet } }
}

public struct FormFill: Codable, Sendable, Equatable {
    public var file: AttachmentRef
    public var project: String?
    public var role: String?
    public var earthPath: String?
}

public struct ShippingLabel: Codable, Sendable, Equatable {
    public var recipient: String
    public var street: String
    public var postalCode: String
    public var city: String
    public var country: String
    public var weightKg: Double?
    public var link: String

    public var address: String {
        [recipient, street, [postalCode, city].filter { $0.isEmpty == false }.joined(separator: " "), country]
            .filter { $0.isEmpty == false }.joined(separator: "\n")
    }
}
