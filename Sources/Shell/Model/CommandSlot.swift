import Design
import Foundation

public struct CommandSlot<Action: Equatable & Sendable>: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case button
        case separator
        case pill
        case more
    }

    public let id: String
    public let action: Action?
    public let kind: Kind
    let priority: Int
    public let cost: Double
    public let off: Bool
    public let signal: Bool
    public let accent: Bool

    public init(id: String, action: Action?, kind: Kind = .button, priority: Int = 0, cost: Double = Tokens.Size.symbolSize,
                off: Bool = false, signal: Bool = false, accent: Bool = false) {
        self.id = id
        self.action = action
        self.kind = kind
        self.priority = priority
        self.cost = cost
        self.off = off
        self.signal = signal
        self.accent = accent
    }

    public static var separator: CommandSlot {
        CommandSlot(id: "separator", action: nil, kind: .separator, cost: Tokens.Size.hairline)
    }

    public static var more: CommandSlot {
        CommandSlot(id: "more", action: nil, kind: .more)
    }
}
