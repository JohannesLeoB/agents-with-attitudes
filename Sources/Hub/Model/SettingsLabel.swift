import Core
import Design
import Foundation

public enum SettingsLabel: String, CaseIterable, Sendable {
    case version
    case branch
    case database

    public var key: String { "settings.label." + rawValue }
}
