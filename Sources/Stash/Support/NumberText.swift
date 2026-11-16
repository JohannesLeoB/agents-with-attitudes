import Foundation

public enum NumberText {
    public static func parse(_ text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, let value = Double(cleaned), value.isFinite else { return nil }
        return value
    }

    public static func leading(_ text: String) -> (value: Double, estimate: Bool)? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let estimate = marksEstimate(trimmed)
        if let exact = parse(trimmed) { return (exact, estimate) }
        guard let range = trimmed.range(of: #"[-+]?\d[\d.,]*"#, options: .regularExpression) else { return nil }
        var token = String(trimmed[range])
        while let last = token.last, last == "." || last == "," { token.removeLast() }
        let dots = token.filter { $0 == "." }.count
        let commas = token.filter { $0 == "," }.count
        if dots > 0, commas > 0 {
            let decimalIsComma = (token.lastIndex(of: ",") ?? token.startIndex) > (token.lastIndex(of: ".") ?? token.startIndex)
            token = decimalIsComma
                ? token.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
                : token.replacingOccurrences(of: ",", with: "")
        } else if commas > 0 {
            token = commas == 1 ? token.replacingOccurrences(of: ",", with: ".") : token.replacingOccurrences(of: ",", with: "")
        } else if dots > 1 {
            token = token.replacingOccurrences(of: ".", with: "")
        }
        guard let value = Double(token), value.isFinite else { return nil }
        return (value, estimate)
    }

    public static func marksEstimate(_ text: String) -> Bool {
        let lowered = text.lowercased()
        if lowered.contains("~") || lowered.contains("≈") { return true }
        let words = lowered.split { !$0.isLetter }
        return words.contains("ca") || words.contains("circa") || words.contains("etwa")
    }

    public static func count(_ value: Double) -> Int? {
        guard value.isFinite, abs(value) < 1e9 else { return nil }
        return max(0, Int(value.rounded()))
    }

    public static func format(_ value: Double?) -> String {
        guard let value else { return "" }
        if value == value.rounded(), abs(value) < 1e9 { return String(Int(value)) }
        return String(value)
    }
}
