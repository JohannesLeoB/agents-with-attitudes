import Foundation

public struct ToolResult: Sendable, Equatable {
    var lines: [Phrase]
    var isError: Bool
    var cards: [ContentBlock]
    var foreignSource: String?

    init(lines: [Phrase], isError: Bool = false, cards: [ContentBlock] = []) {
        self.lines = lines
        self.isError = isError
        self.cards = cards
    }

    init(_ line: Phrase, isError: Bool = false, cards: [ContentBlock] = []) {
        self.init(lines: [line], isError: isError, cards: cards)
    }

    static func failure(_ key: String, _ arguments: String...) -> ToolResult {
        ToolResult(.key(key, arguments), isError: true)
    }

    static func notConnected(_ connector: String) -> ToolResult {
        ToolResult(.nested(notConnectedKey, [.key("settings.service." + connector + ".name", [])]), isError: true)
    }

    public static let notConnectedKey = "assistant.notConnected"

    func render(_ text: any TextPort) -> String {
        let body = lines.map { $0.render(text) }.joined(separator: "\n")
        guard let foreignSource else { return body }
        return ForeignText.wrap(body, source: foreignSource)
    }
}
