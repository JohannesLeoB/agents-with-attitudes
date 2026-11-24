import Foundation

struct MaterialLexicon: Sendable {
    struct Hit: Equatable, Sendable {
        let canonical: String
        let category: String
        let emit: String?
    }

    struct Entry: Sendable {
        let canonical: String
        let category: String
        let emit: String?
        let surfaces: [String]
    }

    private struct IndexItem: Sendable {
        let surface: [Character]
        let entry: Int
        let boundary: Bool
    }

    let entries: [Entry]
    private let rewrites: [(String, String)]
    private let worktopCategories: Set<String>
    private let index: [IndexItem]

    init(_ lexicon: EstimatePack.Lexicon) {
        let all = lexicon.entries.map { Entry(canonical: $0.canonical, category: $0.category, emit: $0.emit, surfaces: $0.surfaces) }
        entries = all
        rewrites = lexicon.rewrites.map { ($0.from, $0.to) }
        worktopCategories = Set(lexicon.worktopCategories)
        var items: [IndexItem] = []
        for (position, entry) in all.enumerated() {
            for surface in entry.surfaces {
                let chars = Array(surface)
                items.append(IndexItem(surface: chars, entry: position, boundary: chars.count <= 3))
            }
        }
        index = items.enumerated()
            .sorted { lhs, rhs in
                lhs.element.surface.count != rhs.element.surface.count
                    ? lhs.element.surface.count > rhs.element.surface.count
                    : lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    private func isBoundary(_ chars: [Character], _ pos: Int) -> Bool {
        if pos < 0 || pos >= chars.count { return true }
        return !chars[pos].isLetter
    }

    private func match(_ pattern: [Character], in chars: [Character], consumed: [Bool], boundary: Bool) -> Range<Int>? {
        let n = chars.count, m = pattern.count
        if m == 0 || m > n { return nil }
        var i = 0
        while i <= n - m {
            var ok = true
            var k = 0
            while k < m {
                if consumed[i + k] || chars[i + k] != pattern[k] { ok = false; break }
                k += 1
            }
            if ok && boundary {
                if !isBoundary(chars, i - 1) || !isBoundary(chars, i + m) { ok = false }
            }
            if ok { return i ..< (i + m) }
            i += 1
        }
        return nil
    }

    func hits(in rawText: String) -> [Hit] {
        var text = rawText.lowercased()
        for (a, b) in rewrites { text = text.replacingOccurrences(of: a, with: b) }
        let chars = Array(text)
        var consumed = [Bool](repeating: false, count: chars.count)
        var hits: [Hit] = []
        var seen = Set<String>()
        for item in index {
            if let range = match(item.surface, in: chars, consumed: consumed, boundary: item.boundary) {
                for j in range { consumed[j] = true }
                let entry = entries[item.entry]
                let key = entry.canonical + "|" + entry.category
                if !seen.contains(key) {
                    seen.insert(key)
                    hits.append(Hit(canonical: entry.canonical, category: entry.category, emit: entry.emit))
                }
            }
        }
        return hits
    }

    func materialCanonicals(in text: String) -> Set<String> {
        var set = Set<String>()
        for hit in hits(in: text) { if let emit = hit.emit { set.insert(emit) } }
        return set
    }

    func mentionsWorktopSurface(in text: String) -> Bool {
        !worktopCategories.isDisjoint(with: hits(in: text).map(\.category))
    }
}
