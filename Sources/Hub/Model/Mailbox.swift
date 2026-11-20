import Foundation

public struct Mailbox: SyncRecord, Equatable {
    public var id: String
    public var connector: Connector.ID
    public var name: String
    public var role: String

    public init(id: String, connector: Connector.ID, name: String, role: String) {
        self.id = id
        self.connector = connector
        self.name = name
        self.role = role
    }
}

public enum MailboxDisplay: String, CaseIterable, Sendable {
    case ownName
    case localPart
    case domain

    public func text(title: String, account: String) -> String {
        switch self {
        case .ownName:
            let name = title.trimmingCharacters(in: .whitespaces)
            return name.isEmpty ? Self.local(account) : name
        case .localPart: return Self.local(account)
        case .domain: return Self.domain(account)
        }
    }

    public func choice(title: String, account: String) -> String? {
        switch self {
        case .ownName:
            let name = title.trimmingCharacters(in: .whitespaces)
            return name.isEmpty ? nil : name
        case .localPart: return Self.local(account)
        case .domain: return Self.domain(account)
        }
    }

    public static func local(_ account: String) -> String {
        let part = account.split(separator: "@", omittingEmptySubsequences: false).first.map(String.init) ?? ""
        return (part.isEmpty ? account : part) + "@"
    }

    public static func domain(_ account: String) -> String {
        let parts = account.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false)
        let part = parts.count > 1 ? String(parts[1]) : ""
        return "@" + (part.isEmpty ? account : part)
    }
}

public enum MailboxRange: String, CaseIterable, Sendable {
    case days30
    case days90
    case year
    case all

    public static let standard = MailboxRange.days30
    public static let earliest = Date(timeIntervalSince1970: 631_152_000)

    public var days: Int? {
        switch self {
        case .days30: 30
        case .days90: 90
        case .year: 365
        case .all: nil
        }
    }

    public func cutoff(from now: Date) -> Date? {
        days.map { now.addingTimeInterval(-Double($0) * 86_400) }
    }

    public func resolved(in offered: [MailboxRange]) -> MailboxRange {
        if offered.contains(self) { return self }
        return offered.contains(.standard) ? .standard : (offered.first ?? .standard)
    }

    public var key: String {
        switch self {
        case .days30: "settings.mailStore.period.d30"
        case .days90: "settings.mailStore.period.d90"
        case .year: "settings.mailStore.period.y1"
        case .all: "settings.mailStore.period.all"
        }
    }
}

public struct MailboxSignature: Equatable, Sendable {
    public var text: String
    public var onCompose: Bool
    public var aboveQuote: Bool

    public init(text: String, onCompose: Bool = true, aboveQuote: Bool = false) {
        self.text = text
        self.onCompose = onCompose
        self.aboveQuote = aboveQuote
    }

    public var block: String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    public var name: String? {
        block?.split(whereSeparator: \.isNewline).first.map(String.init)
    }
}

public enum ServerCopy: String, CaseIterable, Sendable {
    case keep
    case day
    case week
    case month
    case deleted

    public static let standard = ServerCopy.keep

    public var days: Int? {
        switch self {
        case .day: 1
        case .week: 7
        case .month: 30
        case .keep, .deleted: nil
        }
    }

    public var key: String { "settings.account.serverCopy." + rawValue }
}
