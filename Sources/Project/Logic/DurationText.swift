import Foundation

public enum DurationText {
    public static func seconds(_ text: String) -> Int? {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().replacingOccurrences(of: ",", with: ".")
        guard !clean.isEmpty else { return nil }
        let minute = 60.0
        let hour = minute * minute
        let parts = clean.split(separator: ":", omittingEmptySubsequences: false)
        if parts.count == 2, let hours = Double(parts[0].trimmingCharacters(in: .whitespaces)),
           let minutes = Double(parts[1].trimmingCharacters(in: .whitespaces)) {
            return positive(hours * hour + minutes * minute)
        }
        for (suffix, unit) in [("min", minute), ("m", minute), ("std", hour), ("h", hour)] where clean.hasSuffix(suffix) {
            guard let value = Double(clean.dropLast(suffix.count).trimmingCharacters(in: .whitespaces)) else { return nil }
            return positive(value * unit)
        }
        return Double(clean).flatMap { positive($0 * hour) }
    }

    private static func positive(_ seconds: Double) -> Int? {
        let rounded = Int(seconds.rounded())
        return rounded > 0 ? rounded : nil
    }
}
