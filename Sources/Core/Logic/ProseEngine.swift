import Foundation

public enum ProseEngine {
    static let proposalMark = ">>"
    static let fence = "```"
    static let bulletMarks = ["- ", "* ", "\u{2022} "]
    static let citeOpen = "[^"
    static let citeClose = "]"
    static var citePattern: Regex<(Substring, Substring)> { /\[\^(\d+)\]/ }

    public static func citation(_ number: Int) -> String {
        citeOpen + String(number) + citeClose
    }

    public static func citations(in text: String) -> [(range: Range<String.Index>, number: Int)] {
        text.matches(of: citePattern).compactMap { match in Int(match.output.1).map { (match.range, $0) } }
    }

    public static func uncited(_ text: String) -> String {
        text.replacing(citePattern, with: "")
    }

    public static func read(_ text: String) -> ProseText {
        var proposals: [String] = []
        var kept: [String] = []
        for line in text.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix(proposalMark) {
                let proposal = trimmed.dropFirst(proposalMark.count).trimmingCharacters(in: .whitespaces)
                if !proposal.isEmpty { proposals.append(proposal) }
            } else {
                kept.append(line)
            }
        }
        return ProseText(pieces: pieces(kept), proposals: proposals)
    }

    public static func plain(_ text: String) -> String {
        read(uncited(text)).pieces.map(plain).joined(separator: " ")
    }

    static func plain(_ piece: ProsePiece) -> String {
        switch piece {
        case .heading(let text), .paragraph(let text), .quote(let text), .code(let text): text
        case .bullets(let items), .numbered(let items): items.joined(separator: " ")
        case .table(let header, let rows): ([header] + rows).map { $0.joined(separator: " \u{00B7} ") }.joined(separator: " ")
        case .rule: ""
        }
    }

    static func pieces(_ lines: [String]) -> [ProsePiece] {
        var result: [ProsePiece] = []
        var paragraph: [String] = []
        var index = 0
        func flush() {
            let text = paragraph.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { result.append(.paragraph(text)) }
            paragraph = []
        }
        func trimmed(_ at: Int) -> String { lines[at].trimmingCharacters(in: .whitespaces) }
        while index < lines.count {
            let line = trimmed(index)
            if line.isEmpty {
                flush()
                index += 1
            } else if line.hasPrefix(fence) {
                flush()
                var body: [String] = []
                index += 1
                while index < lines.count, !trimmed(index).hasPrefix(fence) {
                    body.append(lines[index])
                    index += 1
                }
                index += 1
                result.append(.code(body.joined(separator: "\n")))
            } else if let heading = heading(line) {
                flush()
                result.append(.heading(heading))
                index += 1
            } else if isRule(line) {
                flush()
                result.append(.rule)
                index += 1
            } else if let header = row(line), index + 1 < lines.count, isDivider(trimmed(index + 1)) {
                flush()
                var rows: [[String]] = []
                index += 2
                while index < lines.count, let cells = row(trimmed(index)) {
                    rows.append(pad(cells, to: header.count))
                    index += 1
                }
                result.append(.table(header: header, rows: rows))
            } else if bullet(line) != nil {
                flush()
                var items: [String] = []
                while index < lines.count, let item = bullet(trimmed(index)) {
                    items.append(item)
                    index += 1
                }
                result.append(.bullets(items))
            } else if number(line) != nil {
                flush()
                var items: [String] = []
                while index < lines.count, let item = number(trimmed(index)) {
                    items.append(item)
                    index += 1
                }
                result.append(.numbered(items))
            } else if line.hasPrefix(">") {
                flush()
                var quoted: [String] = []
                while index < lines.count, trimmed(index).hasPrefix(">") {
                    quoted.append(trimmed(index).dropFirst().trimmingCharacters(in: .whitespaces))
                    index += 1
                }
                result.append(.quote(quoted.joined(separator: "\n")))
            } else {
                paragraph.append(line)
                index += 1
            }
        }
        flush()
        return result
    }

    static func heading(_ line: String) -> String? {
        let hashes = line.prefix { $0 == "#" }.count
        guard hashes > 0, line.dropFirst(hashes).first == " " else { return nil }
        return line.dropFirst(hashes).trimmingCharacters(in: .whitespaces)
    }

    static func isRule(_ line: String) -> Bool {
        let compact = line.replacingOccurrences(of: " ", with: "")
        guard compact.count >= 3, let first = compact.first, "-*_".contains(first) else { return false }
        return compact.allSatisfy { $0 == first }
    }

    static func bullet(_ line: String) -> String? {
        for mark in bulletMarks where line.hasPrefix(mark) {
            return line.dropFirst(mark.count).trimmingCharacters(in: .whitespaces)
        }
        return nil
    }

    static func number(_ line: String) -> String? {
        let digits = line.prefix { $0.isNumber }
        guard !digits.isEmpty else { return nil }
        let rest = line.dropFirst(digits.count)
        guard let mark = rest.first, mark == "." || mark == ")", rest.dropFirst().first == " " else { return nil }
        return rest.dropFirst(2).trimmingCharacters(in: .whitespaces)
    }

    static func row(_ line: String) -> [String]? {
        guard line.hasPrefix("|"), line.count > 1 else { return nil }
        var inner = line.dropFirst()
        if inner.hasSuffix("|") { inner = inner.dropLast() }
        return inner.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    static func isDivider(_ line: String) -> Bool {
        guard let cells = row(line), !cells.isEmpty else { return false }
        return cells.allSatisfy { cell in cell.contains("-") && cell.allSatisfy { "-: ".contains($0) } }
    }

    static func pad(_ cells: [String], to count: Int) -> [String] {
        guard count > 0 else { return cells }
        if cells.count >= count { return Array(cells.prefix(count)) }
        return cells + Array(repeating: "", count: count - cells.count)
    }
}
