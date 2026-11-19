import Foundation

public struct ConversationGroup: Identifiable, Equatable, Sendable {
    public enum Kind: String, Equatable, Sendable {
        case pinned
        case today
        case yesterday
        case earlier
    }

    public let kind: Kind
    public let conversations: [Conversation]

    public var id: String { kind.rawValue }
}

public enum ConversationGroupEngine {
    public static func groups(_ conversations: [Conversation], now: Date = Date(), calendar: Calendar = .current) -> [ConversationGroup] {
        let pinned = conversations.filter(\.pinned)
        let rest = conversations.filter { !$0.pinned }
        let today = rest.filter { calendar.isDate($0.updated, inSameDayAs: now) }
        let before = calendar.date(byAdding: .day, value: -1, to: now)
        let yesterday = rest.filter { conversation in before.map { calendar.isDate(conversation.updated, inSameDayAs: $0) } == true }
        let earlier = rest.filter { conversation in !today.contains(conversation) && !yesterday.contains(conversation) }
        return [(ConversationGroup.Kind.pinned, pinned), (.today, today), (.yesterday, yesterday), (.earlier, earlier)]
            .filter { !$0.1.isEmpty }
            .map { ConversationGroup(kind: $0.0, conversations: $0.1) }
    }
}
