import Foundation

public struct ConversationGroup: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case pinned
        case today
        case yesterday
        case area(String)
    }

    public let kind: Kind
    public let conversations: [Conversation]

    public var id: String {
        switch kind {
        case .pinned: "pinned"
        case .today: "today"
        case .yesterday: "yesterday"
        case .area(let area): "area." + area
        }
    }
}

public enum ConversationGroupEngine {
    public static func groups(_ conversations: [Conversation], now: Date = Date(), calendar: Calendar = .current) -> [ConversationGroup] {
        let pinned = conversations.filter(\.pinned)
        let rest = conversations.filter { !$0.pinned }
        let today = rest.filter { calendar.isDate($0.updated, inSameDayAs: now) }
        let yesterday = rest.filter { calendar.isDateInYesterday($0.updated) && !calendar.isDate($0.updated, inSameDayAs: now) }
        let earlier = rest.filter { conversation in !today.contains(conversation) && !yesterday.contains(conversation) }
        var areas: [String] = []
        for conversation in earlier where !areas.contains(conversation.area) { areas.append(conversation.area) }
        var result: [ConversationGroup] = []
        if !pinned.isEmpty { result.append(ConversationGroup(kind: .pinned, conversations: pinned)) }
        if !today.isEmpty { result.append(ConversationGroup(kind: .today, conversations: today)) }
        if !yesterday.isEmpty { result.append(ConversationGroup(kind: .yesterday, conversations: yesterday)) }
        for area in areas {
            result.append(ConversationGroup(kind: .area(area), conversations: earlier.filter { $0.area == area }))
        }
        return result
    }
}
