import Hub
import Observation

@MainActor
@Observable
final class SettingsAsk {
    var command: SettingsCommand? {
        didSet {
            if command != .switchOff { off = nil }
        }
    }
    var off: SupplyOff?

    func switchOff(_ capability: Capability, of connector: Connector.ID) {
        command = .switchOff
        off = SupplyOff(connector: connector, capability: capability)
    }
}
