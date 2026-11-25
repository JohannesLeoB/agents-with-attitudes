import Foundation
import Shell

/// Icons of item groups, read once from the stash pack; the groups themselves come from the data.
public enum GroupIcons {
    nonisolated(unsafe) public private(set) static var icons: [String: Icon] = [:]

    public static func load(_ url: URL?) {
        struct File: Decodable { let icons: [String: String] }
        guard let url, let data = try? Data(contentsOf: url), let file = try? JSONDecoder().decode(File.self, from: data) else { return }
        icons = file.icons.compactMapValues(Icon.init(rawValue:))
    }

    public static func known(_ group: String) -> Icon? { icons[group] }

    public static func icon(for group: String) -> Icon { icons[group] ?? .folder }
}
