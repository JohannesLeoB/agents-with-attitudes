import Estimate
import Foundation

indirect enum Phrase: Codable, Sendable, Equatable {
    case key(String, [String])
    case raw(String)
    case notice(EstimateNote)
    case join([Phrase], String)
    case nested(String, [Phrase])

    static func make(_ key: String, _ arguments: String...) -> Phrase {
        .key(key, arguments)
    }

    func render(_ text: any TextPort) -> String {
        switch self {
        case .key(let key, let arguments): text.text(key, arguments)
        case .raw(let value): value
        case .notice(let notice): Self.render(notice, text)
        case .join(let parts, let separator): parts.map { $0.render(text) }.joined(separator: separator)
        case .nested(let key, let arguments): text.text(key, arguments.map { $0.render(text) })
        }
    }

    private static func render(_ notice: EstimateNote, _ text: any TextPort) -> String {
        let words = notice.arguments.map { $0.hasPrefix("estimate.") ? text.text($0, []) : $0 }
        return text.text(notice.key, notice.key == EstimateNote.openFieldsHint ? [words.joined(separator: ", ")] : words)
    }
}
