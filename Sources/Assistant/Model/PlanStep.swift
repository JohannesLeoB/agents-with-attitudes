import Foundation

public struct PlanStep: Codable, Sendable, Equatable {
    public enum State: String, Codable, Sendable, CaseIterable {
        case pending
        case active
        case done
    }

    public var text: String
    public var state: State

    public init(text: String, state: State = .pending) {
        self.text = text
        self.state = state
    }

    static func render(_ steps: [PlanStep]) -> String {
        steps.enumerated().map { index, step in
            let mark = switch step.state {
            case .pending: "[ ]"
            case .active: "[>]"
            case .done: "[x]"
            }
            return "\(index + 1). \(mark) \(step.text)"
        }.joined(separator: "\n")
    }
}
