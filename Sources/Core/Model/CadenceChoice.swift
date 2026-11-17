import Foundation

public enum CadenceChoice: String, CaseIterable, Sendable {
    case automatic
    case off
    case manual
    case seconds30
    case minute1
    case minutes5
    case minutes15
    case minutes30
    case hour1
    case hours6

    public var key: String { "settings.cadence." + rawValue }

    public var cadence: Cadence {
        switch self {
        case .automatic: .push
        case .off: .off
        case .manual: .manual
        case .seconds30: .every(.seconds(30))
        case .minute1: .every(.seconds(60))
        case .minutes5: .every(.seconds(300))
        case .minutes15: .every(.seconds(900))
        case .minutes30: .every(.seconds(1800))
        case .hour1: .every(.seconds(3600))
        case .hours6: .every(.seconds(21600))
        }
    }

    public init?(_ cadence: Cadence) {
        guard let match = Self.allCases.first(where: { $0.cadence == cadence }) else { return nil }
        self = match
    }
}
