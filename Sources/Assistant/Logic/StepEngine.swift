import Foundation

public struct TurnStep: Equatable, Sendable {
    public let label: String
    public let failed: Bool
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
            guard case .activity(let label, let failed) = block else {
                pieces.append(.block(block))
                continue
            }
            let step = TurnStep(label: label, failed: failed)
            if case .steps(let steps) = pieces.last {
                pieces[pieces.count - 1] = .steps(steps + [step])
            } else {
                pieces.append(.steps([step]))
            }
        }
        return pieces
    }

    public static func topics(_ steps: [TurnStep]) -> [String] {
        var seen = Set<String>()
        return steps.map(topic).filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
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
