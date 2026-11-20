import AppKit
import Chrome
import Core
import Design
import Hub
import Observation
import Shell
import SwiftUI
import UniformTypeIdentifiers

struct LockCard: View {
    @Environment(\.appearance) private var appearance
    let state: SettingsState

    var body: some View {
        VStack(spacing: 0) {
            FieldRow(label: appearance.text("settings.lock.label")) {
                ToggleSwitch(isOn: Binding(get: { state.lockOn }, set: { state.setLockOn($0) }), labelKey: "settings.lock.label")
            }
            ChoiceRow(
                labelKey: "settings.lock.after", line: false, current: state.lockDelay, choices: LockDelay.allCases,
                key: { $0.key }, pick: { state.setLockDelay($0) })
        }
    }
}
