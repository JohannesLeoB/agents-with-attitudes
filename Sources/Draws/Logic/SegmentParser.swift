import Foundation

public enum SegmentParser {
    static let segmentMinimum = 100
    static let grouping: Set<Character> = [".", "\u{00A0}", "\u{202F}", "'"]

    public static func parse(_ text: String) -> [Segment] {
        var segments: [Segment] = []
        for token in text.lowercased().split(whereSeparator: { $0 == " " || $0.isNewline || $0 == "\t" || $0 == "," || $0 == ";" }) {
            let run = token.prefix { $0.isNumber || grouping.contains($0) }
            let letters = String(token.dropFirst(run.count).filter(\.isLetter))
            guard let number = Int(run.filter(\.isNumber)) else { continue }
            if number >= segmentMinimum {
                segments.append(Segment(width: number, kind: kind(letters), count: letters == "s" ? 1 : 0))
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
