import Foundation

public struct TurnStep: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case done
        case running
        case failed
    }

    public let label: String
    public let state: State
    public let seconds: Double?

    public var failed: Bool { state == .failed }

    public var name: String { StepEngine.split(label).name }

    public var detail: String? { StepEngine.split(label).detail }
}

public enum TurnPiece: Equatable, Sendable {
    case steps([TurnStep])
    case block(TurnBlock)
}

public enum StepEngine {
    static let detailMark = " \u{00B7} "
    static let valueMark = ": "

    public static func pieces(_ blocks: [TurnBlock]) -> [TurnPiece] {
        var pieces: [TurnPiece] = []
        for block in blocks {
            let step: TurnStep
            switch block {
            case .activity(let label, let failed, let seconds):
                step = TurnStep(label: label, state: failed ? .failed : .done, seconds: seconds)
            case .running(let label):
                step = TurnStep(label: label, state: .running, seconds: nil)
            default:
                pieces.append(.block(block))
                continue
            }
            if case .steps(let steps) = pieces.last {
                pieces[pieces.count - 1] = .steps(steps + [step])
            } else {
                pieces.append(.steps([step]))
            }
        }
        return pieces
    }

    public static func seconds(_ steps: [TurnStep]) -> Double? {
        let known = steps.compactMap(\.seconds)
        return known.isEmpty ? nil : known.reduce(0, +)
    }

    public static func topics(_ steps: [TurnStep]) -> [String] {
        var seen = Set<String>()
        return steps.filter { $0.state == .done }.map(topic).filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }

    static func split(_ label: String) -> (name: String, detail: String?) {
        guard let range = label.range(of: detailMark) else { return (label, nil) }
        let detail = String(label[range.upperBound...]).trimmingCharacters(in: .whitespaces)
        return (String(label[..<range.lowerBound]), detail.isEmpty ? nil : detail)
    }

    static func topic(_ step: TurnStep) -> String {
        let label = step.label
        if let range = label.range(of: detailMark) {
            return (String(label[range.upperBound...]) as NSString).lastPathComponent
        }
        if let range = label.range(of: valueMark) {
            return String(label[range.upperBound...])
        }
        return label.split(separator: " ").first.map(String.init) ?? label
    }
}
