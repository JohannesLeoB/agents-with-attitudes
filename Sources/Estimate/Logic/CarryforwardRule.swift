import Foundation

enum CarryforwardRule {
    static func isForbiddenContext(_ text: String, words: [String]) -> Bool {
        let lower = text.lowercased()
        return words.contains { lower.contains($0) }
    }
}
