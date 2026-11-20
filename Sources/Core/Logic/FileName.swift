import Foundation

public enum FileName {
    private static let suffixLimit = 6
    public static let nameLimit = 96
    private static let extensionLimit = 16
    private static let forbidden = CharacterSet(charactersIn: "/:\\").union(.controlCharacters)

    public static func safe(_ name: String, replacement: Character = "_", fallback: String) -> String {
        let swapped = name.unicodeScalars.map { forbidden.contains($0) ? String(replacement) : String($0) }.joined()
        var cleaned = swapped.trimmingCharacters(in: .whitespacesAndNewlines)
        while cleaned.hasPrefix(".") { cleaned.removeFirst() }
        if cleaned.isEmpty { return fallback }
        guard cleaned.utf8.count > nameLimit else { return cleaned }
        let suffix = (cleaned as NSString).pathExtension
        let tail = suffix.isEmpty || suffix.utf8.count > extensionLimit ? "" : "." + suffix
        var stem = String(cleaned.dropLast(tail.count))
        while !stem.isEmpty, stem.utf8.count + tail.utf8.count > nameLimit { stem.removeLast() }
        return stem.isEmpty ? fallback + tail : stem + tail
    }

    public static func suffix(_ name: String) -> String {
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return "" }
        let suffix = name[dot...]
        return suffix.count > 1 && suffix.count <= suffixLimit && !suffix.contains(" ") ? String(suffix) : ""
    }

    public static func stem(_ name: String) -> String {
        String(name.dropLast(suffix(name).count))
    }
}
