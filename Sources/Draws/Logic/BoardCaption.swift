import Foundation

public enum BoardCaption {
    public static let stampDigits = 4

    public static func lines(_ url: URL) -> [String] {
        [url.deletingLastPathComponent().lastPathComponent, title(url.lastPathComponent)]
    }

    public static func title(_ name: String) -> String {
        var words = (name as NSString).deletingPathExtension
            .replacingOccurrences(of: "_", with: " ").replacingOccurrences(of: "-", with: " ")
            .split(separator: " ").map(String.init)
        while let last = words.last, last.count >= stampDigits, last.allSatisfy(\.isNumber) { words.removeLast() }
        return words.joined(separator: " ")
    }
}
