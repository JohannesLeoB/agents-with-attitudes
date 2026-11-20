import AppKit
import Chrome
import Core
import Design
import Hub
import Observation
import Shell
import SwiftUI
import UniformTypeIdentifiers

struct ProfileCard: View {
    @Environment(\.appearance) private var appearance
    let state: SettingsState

    private var profile: UserProfile { state.profile }

    var body: some View {
        VStack(spacing: 0) {
            FieldRow(label: appearance.text("settings.identity.name")) {
                ValueField(text: bind(\.name), labelKey: "settings.identity.name", prompt: appearance.text(SettingsKeys.valueEmpty),
                           onEnd: { state.finishProfile() })
            }
            FieldRow(label: appearance.text("settings.identity.role")) {
                ValueField(text: bind(\.role), labelKey: "settings.identity.role", prompt: appearance.text(SettingsKeys.valueEmpty),
                           onEnd: { state.finishProfile() })
            }
            FieldRow(label: appearance.text("settings.identity.code")) {
                ValueField(
                    text: Binding(get: { profile.code }, set: { value in state.updateProfile { $0.code = String(value.prefix(Initials.codeLength)) } }),
                    labelKey: "settings.identity.code",
                    prompt: Initials.from(profile.name).isEmpty ? appearance.text(SettingsKeys.valueEmpty) : Text(verbatim: Initials.from(profile.name)),
                    fit: .whole)
            }
            FieldRow(label: appearance.text("settings.identity.phone")) {
                ValueField(text: bind(\.phone), labelKey: "settings.identity.phone", prompt: appearance.text(SettingsKeys.valueEmpty), fit: .whole)
            }
            FieldRow(label: appearance.text("settings.identity.birthdays"), line: false) {
                ToggleSwitch(
                    isOn: Binding(get: { profile.birthdays }, set: { value in state.updateProfile { $0.birthdays = value } }),
                    labelKey: "settings.identity.birthdays")
            }
        }
    }

    private func bind(_ path: WritableKeyPath<UserProfile, String>) -> Binding<String> {
        Binding(get: { profile[keyPath: path] }, set: { value in state.updateProfile { $0[keyPath: path] = value } })
    }
}
