import Foundation

public enum ImprintEntry: String, CaseIterable, Sendable {
    case author
    case rights
    case signature

    public var key: String { "settings.imprint.row." + rawValue }

    public var promptKey: String { key + ".prompt" }

    var storageKey: String { SettingsKey.imprintEntry(rawValue) }
}
