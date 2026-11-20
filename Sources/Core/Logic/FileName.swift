import Foundation

public enum FileName {
    private static let suffixLimit = 6

    public static func suffix(_ name: String) -> String {
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return "" }
        let suffix = name[dot...]
        return suffix.count > 1 && suffix.count <= suffixLimit && !suffix.contains(" ") ? String(suffix) : ""
    }

    public static func stem(_ name: String) -> String {
        String(name.dropLast(suffix(name).count))
    }
}
