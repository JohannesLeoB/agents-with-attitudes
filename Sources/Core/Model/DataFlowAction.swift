import Foundation

public enum DataFlowAction: String, CaseIterable, Sendable {
    case pull
    case apply
    case write
    case migrate
    case undo

    public var key: String { "settings.flows.action." + rawValue }
}
