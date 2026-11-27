import Foundation

public struct ProjectTerms: Sendable, Equatable {
    public let number: String
    public let customer: String

    public init(number: String, customer: String) {
        self.number = number.trimmingCharacters(in: .whitespacesAndNewlines)
        self.customer = customer.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public init(of project: Project) {
        self.init(number: project.number, customer: project.facts.customer.isEmpty ? project.customer : project.facts.customer)
    }

    public var queries: [String] {
        [number, customer].filter { !$0.isEmpty }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
    }

    public func pick<Item>(_ items: [Item], text: (Item) -> String) -> [Item] {
        let marked = items.map { item in
            let words = text(item)
            return (item, Self.holds(words, number), Self.holds(words, customer))
        }
        let both = marked.filter { $0.1 && $0.2 }
        if !both.isEmpty { return both.map(\.0) }
        let numbered = marked.filter(\.1)
        if !numbered.isEmpty { return numbered.map(\.0) }
        return marked.filter(\.2).map(\.0)
    }

    static func holds(_ text: String, _ word: String) -> Bool {
        guard !word.isEmpty else { return false }
        let pattern = "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: word) + "(?![\\p{L}\\p{N}])"
        return text.range(of: pattern, options: [.regularExpression, .caseInsensitive, .diacriticInsensitive]) != nil
    }
}
