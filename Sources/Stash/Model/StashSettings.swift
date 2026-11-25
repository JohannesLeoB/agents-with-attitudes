import Foundation

public enum StashSettings {
    public static let prefix = "stash."

    public enum Key: String, CaseIterable {
        case viewMode, sortOption, groupBy, basketTiles

        public var name: String { StashSettings.prefix + rawValue }
    }

    public static let retired = ["leftWidth", "rightWidth", "leftFolded", "rightFolded", "didSeedStartData", "stash.didSeedStartData"]

    public static func migrate(_ defaults: UserDefaults = .standard) {
        for key in retired { defaults.removeObject(forKey: key) }
        for key in Key.allCases {
            guard defaults.object(forKey: key.name) == nil, let old = defaults.object(forKey: key.rawValue) else { continue }
            defaults.set(old, forKey: key.name)
            defaults.removeObject(forKey: key.rawValue)
        }
    }

    public static func choice<T: RawRepresentable>(_ key: Key, as type: T.Type, fallback: T, defaults: UserDefaults = .standard) -> T where T.RawValue == String {
        defaults.string(forKey: key.name).flatMap(T.init(rawValue:)) ?? fallback
    }
}
