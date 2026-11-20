import Foundation

struct MatchAmbiguity: Error, Equatable {
    let candidates: [String]

    func failure(_ query: String) -> ToolResult {
        .failure("assistant.match.many", query, candidates.prefix(ListingEngine.rowLimit).joined(separator: "; "))
    }
}
