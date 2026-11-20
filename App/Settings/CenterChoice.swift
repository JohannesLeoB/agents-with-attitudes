import Chrome
import Core
import Design
import Hub
import Observation
import Shell
import Stash
import SwiftUI

@MainActor @Observable
final class CenterChoice {
    private var chosen: [SettingsGroup: RowsLayout] = [:]

    func layout(_ group: SettingsGroup, gait: Gait) -> RowsLayout {
        chosen[group] ?? Self.standard(group, gait: gait)
    }

    func toggle(_ group: SettingsGroup, gait: Gait) {
        chosen[group] = layout(group, gait: gait).toggled
    }

    private static func standard(_ group: SettingsGroup, gait: Gait) -> RowsLayout {
        switch (group, gait) {
        case (.connections, .playful), (.areas, .playful), (.stashArea, .playful): .tiles
        default: .rows
        }
    }
}
