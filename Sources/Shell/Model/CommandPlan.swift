import Design
import Foundation

public struct CommandPlan<Action: Equatable & Sendable>: Equatable, Sendable {
    public let main: [CommandSlot<Action>]
    public let end: [CommandSlot<Action>]
    public let overflow: [CommandSlot<Action>]
}
