import Foundation

public enum SegmentParser {
    public static let segmentMinimum = 100
    static let grouping: Set<Character> = [".", "\u{00A0}", "\u{202F}", "'"]

    public static func parse(_ text: String) -> [Segment] {
        var segments: [Segment] = []
        for token in text.lowercased().split(whereSeparator: separates) {
            let run = token.prefix { $0.isNumber || grouping.contains($0) }
            let letters = String(token.dropFirst(run.count).filter(\.isLetter))
            guard let number = Int(run.filter(\.isNumber)) else { continue }
            if number >= segmentMinimum {
                segments.append(Segment(width: number, kind: kind(letters), count: letters == "s" ? 1 : 0, code: letters))
            } else if letters == "s", number > 0, let last = segments.indices.last {
                segments[last].kind = .drawers
                segments[last].count = number
            }
        }
        return segments
    }

    public static func total(_ segments: [Segment]) -> Int {
        segments.reduce(0) { $0 + $1.width }
    }

    public static func replacingWidth(in text: String, at index: Int, with width: Int) -> String {
        var found = -1
        var cursor = text.startIndex
        while cursor < text.endIndex {
            guard !separates(text[cursor]) else {
                cursor = text.index(after: cursor)
                continue
            }
            let start = cursor
            while cursor < text.endIndex, !separates(text[cursor]) { cursor = text.index(after: cursor) }
            let run = text[start..<cursor].prefix { $0.isNumber || grouping.contains($0) }
            guard let number = Int(run.filter(\.isNumber)), number >= segmentMinimum else { continue }
            found += 1
            if found == index { return text.replacingCharacters(in: start..<run.endIndex, with: String(width)) }
        }
        return text
    }

    public static func groups(_ text: String) -> (lead: String, groups: [String]) {
        var lead: [Substring] = []
        var groups: [[Substring]] = []
        for token in text.split(whereSeparator: separates) {
            let run = token.prefix { $0.isNumber || grouping.contains($0) }
            if let number = Int(run.filter(\.isNumber)), number >= segmentMinimum {
                groups.append([token])
            } else if groups.isEmpty {
                lead.append(token)
            } else {
                groups[groups.count - 1].append(token)
            }
        }
        return (lead.joined(separator: " "), groups.map { $0.joined(separator: " ") })
    }

    static func origins(from old: String, to new: String) -> [Int?] {
        let before = groups(old).groups.map(key)
        let after = groups(new).groups.map(key)
        var removed = Set<Int>()
        var inserted = Set<Int>()
        for change in after.difference(from: before) {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }
        let kept = before.indices.filter { !removed.contains($0) } + [before.count]
        let placed = after.indices.filter { !inserted.contains($0) } + [after.count]
        var origins = [Int?](repeating: nil, count: after.count)
        var start = (old: 0, new: 0)
        for (old, new) in zip(kept, placed) {
            for step in 0..<min(old - start.old, new - start.new) { origins[start.new + step] = start.old + step }
            if new < after.count { origins[new] = old }
            start = (old + 1, new + 1)
        }
        return origins
    }

    private static func key(_ group: String) -> String {
        String(group.lowercased().split(whereSeparator: separates).first ?? "")
    }

    public static func joined(lead: String, groups: [String]) -> String {
        ([lead] + groups).filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func separates(_ character: Character) -> Bool {
        character == " " || character.isNewline || character == "\t" || character == "," || character == ";"
    }

    static func kind(_ letters: String) -> SegmentKind {
        switch letters {
        case "t": .door
        case "sp": .sink
        case "gs": .dishwasher
        case "s": .drawers
        default: .plain
        }
    }
}
