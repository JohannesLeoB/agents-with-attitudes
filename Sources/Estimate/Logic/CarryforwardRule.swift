import Foundation

enum CarryforwardRule {
    /// Whether the text reads as a sum line, by the pack's words for sums.
    static func isForbiddenContext(_ text: String, words: [String]) -> Bool {
        let lower = text.lowercased()
        return words.contains { lower.contains($0) }
    }
}
