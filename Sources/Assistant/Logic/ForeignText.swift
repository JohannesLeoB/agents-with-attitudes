import Foundation

enum ForeignText {
    static let tag = "foreign_text"
    static let mention = "mention"
    static let skill = "skill"

    static func wrap(_ body: String, source: String) -> String {
        "<\(tag) source=\"\(source)\">\n" + defused(body) + "\n</\(tag)>"
    }

    static func defused(_ body: String) -> String {
        body.replacingOccurrences(of: "<" + tag, with: "<" + tag + "_", options: .caseInsensitive)
            .replacingOccurrences(of: "</" + tag, with: "</" + tag + "_", options: .caseInsensitive)
    }
}
