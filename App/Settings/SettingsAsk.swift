import AppKit
import Chrome
import Core
import Design
import Hub
import Observation
import Shell
import Stash
import SwiftUI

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
