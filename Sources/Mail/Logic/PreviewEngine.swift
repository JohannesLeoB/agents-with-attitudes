import Foundation

enum PreviewEngine {
    private static let lineBreaks = try? NSRegularExpression(pattern: #"\s+(?=(?:Am|On)\s)|(?<=:)\s*(?=[>›])"#)
    private static let quoteRuns = try? NSRegularExpression(pattern: #"(>\s*)+"#)
    private static let dividers = ["-----original", "-----ursprüngliche", "________________________________"]
    private static let sendLines = ["sent from my", "gesendet von meinem"]

    static func text(_ raw: String) -> String {
        var kept: [String] = []
        for line in raw.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let lower = trimmed.lowercased()
            if trimmed == "--" || trimmed == "\u{2014}" || dividers.contains(where: lower.hasPrefix) || sendLines.contains(where: lower.hasPrefix) { break }
            kept.append(trimmed)
        }
        let lines = broken(kept.joined(separator: "\n"))
        var flat = ownText(lines)
        if flat.allSatisfy(\.isWhitespace) { flat = unquoted(lines) }
        if let regex = quoteRuns {
            flat = regex.stringByReplacingMatches(in: flat, range: NSRange(flat.startIndex..., in: flat), withTemplate: " ")
        }
        let words = flat.split(whereSeparator: { $0.isWhitespace })
        var result = words.joined(separator: " ")
        while let last = result.last, "\u{2014}\u{2013}-".contains(last) { result.removeLast() }
        return result.trimmingCharacters(in: .whitespaces)
    }

    static func draft(_ raw: String, signature: String?) -> String {
        let plain = text(raw)
        guard let signature else { return plain }
        let own = plain.split(separator: " ").map(String.init)
        let sign = signature.split(whereSeparator: { $0.isWhitespace }).map(String.init).filter { $0 != "--" }
        guard !own.isEmpty, !sign.isEmpty else { return plain }
        if own.count >= sign.count {
            for start in stride(from: own.count - sign.count, through: 0, by: -1) where Array(own[start..<start + sign.count]) == sign {
                return (own[..<start] + own[(start + sign.count)...]).joined(separator: " ")
            }
        }
        for start in own.indices where own.count - start < sign.count {
            let tail = Array(own[start...])
            if (start == 0 || tail.count >= 2) && tail == Array(sign[..<tail.count]) {
                return own[..<start].joined(separator: " ")
            }
        }
        return plain
    }

    private static func broken(_ text: String) -> String {
        guard let regex = lineBreaks else { return text }
        return regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "\n")
    }

    private static func ownText(_ text: String) -> String {
        var rest = text
        var own: [String] = []
        while true {
            let parts = Quoting.split(rest)
            own.append(parts.body)
            guard let quote = parts.quote else { break }
            rest = after(quote.text)
        }
        return own.joined(separator: " ")
    }

    private static func after(_ quote: String) -> String {
        let lines = quote.components(separatedBy: "\n").dropFirst()
        let tail = lines.drop(while: quoted)
        if tail.isEmpty, lines.count == 1, let line = lines.first, quoted(line) { return afterSentence(line) }
        return tail.joined(separator: "\n")
    }

    private static func quoted(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty || trimmed.hasPrefix(">") || trimmed.hasPrefix("\u{203A}")
    }

    private static func afterSentence(_ line: String) -> String {
        guard let end = line.range(of: #"[.?!\u{2026}]\s+"#, options: .regularExpression) else { return "" }
        return String(line[end.upperBound...])
    }

    private static func unquoted(_ text: String) -> String {
        text.components(separatedBy: "\n").filter { !Quoting.isAttribution($0) }.joined(separator: " ")
    }
}
