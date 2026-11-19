import Core
import Foundation
import Hub

public struct SenderChoice: Identifiable, Equatable, Sendable {
    public let connector: Connector.ID
    public let sender: Participant

    public var id: String { connector + "\n" + sender.address.lowercased() }

    public init(connector: Connector.ID, sender: Participant) {
        self.connector = connector
        self.sender = sender
    }
}

public struct SenderNames: Equatable, Sendable {
    public var chosen: String
    public var profile: String

    public init(chosen: String = "", profile: String = "") {
        self.chosen = chosen
        self.profile = profile
    }
}

public struct Participant: Identifiable, Equatable, Sendable, Codable {
    public let id: Int
    public let name: String
    public let address: String

    public init(id: Int = 0, name: String, address: String) {
        self.id = id
        self.name = name
        self.address = address
    }

    public var initials: String { PersonName.initials(name) }

    public var label: String { name.isEmpty ? address : name }

    public var detail: String { name.isEmpty ? "" : address }

    public var full: String { name.isEmpty ? address : name + " \u{00B7} " + address }

    public var first: String {
        guard !name.isEmpty else { return address }
        let plain = name.replacingOccurrences(of: #"\([^)]*\)?"#, with: " ", options: .regularExpression)
        let parts = plain.split(separator: ",", maxSplits: 1)
        let given = parts.count == 2 ? parts[1] : parts.first ?? ""
        let words = given.split(whereSeparator: { $0.isWhitespace })
        return String(words.first { !$0.hasSuffix(".") } ?? words.first ?? Substring(name))
    }
}

public enum RecipientGroup: Equatable, Sendable {
    case to
    case cc
    case none
}

public struct Recipients: Equatable, Sendable {
    public let to: [Participant]
    public let cc: [Participant]

    public var all: [Participant] { to + cc }

    public var summary: String { RecipientEngine.summary(all) }

    public var unnamed: Bool { all.count == 1 && all[0].name.isEmpty }

    public var more: Int? { all.count > NameLimit.recipientsInline ? all.count - 1 : nil }

    public func group(at index: Int) -> RecipientGroup {
        if index == 0 { return .to }
        return index == to.count && !cc.isEmpty ? .cc : .none
    }
}

public enum RecipientField: String, CaseIterable, Sendable {
    case to
    case cc
    case bcc
}

public struct Suggestion: Identifiable, Equatable, Sendable {
    public var id: String { address.lowercased() }
    public let name: String
    public let address: String
    public let tag: SuggestionTag

    public var initials: String { PersonName.initials(name) }

    public var entry: String { RecipientEngine.entry(name: name, address: address) }
}

public enum SuggestionTag: Equatable, Sendable {
    case contact
    case sender

    public var key: String { self == .contact ? "mail.suggest.contact" : "mail.suggest.sender" }
}
