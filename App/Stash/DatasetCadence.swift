import Chrome
import Foundation
import Stash

enum DatasetCadence: String, CaseIterable {
    case manual
    case minutes15
    case hour1
    case hours6

    var key: String { "settings.cadence." + rawValue }

    var seconds: Int {
        Dictionary(zip(Self.allCases, DatasetLink.cadences)) { first, _ in first }[self] ?? 0
    }

    static func title(_ seconds: Int, in appearance: Appearance) -> String {
        if let match = allCases.first(where: { $0.seconds == seconds }) { return appearance.string(match.key) }
        return Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }
}
