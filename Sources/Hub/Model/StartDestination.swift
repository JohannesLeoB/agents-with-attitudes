import Foundation

public enum StartDestination: String, CaseIterable, Sendable {
    case mail
    case stash
    case settings
    case lastOpen

    public var key: String { "settings.start." + rawValue }

    public var appID: String? {
        switch self {
        case .mail: "mail"
        case .stash: "stash"
        case .settings: "settings"
        case .lastOpen: nil
        }
    }

    static func stored(_ raw: String?) -> StartDestination {
        raw.flatMap(StartDestination.init(rawValue:)) ?? .mail
    }
}
