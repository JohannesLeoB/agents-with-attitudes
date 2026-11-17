import AppKit
import Chrome
import Core
import Design
import Hub
import Observation
import Shell
import SwiftUI
import UniformTypeIdentifiers

@MainActor @Observable
final class AccountActions {
    private(set) var refused: Hint?
    let exporter = ExportState(port: ExportStore())

    func signOut(retiring: Bool, context: SettingsContext) {
        Task {
            refused = nil
            guard await context.flow.signOut(retiring: retiring) else {
                refused = context.flow.failure
                return
            }
            context.state.notify(retiring ? "settings.retire.done" : "settings.signOut.done")
            try? await Task.sleep(for: .seconds(Tokens.Duration.toast))
            if let error = await AppRelaunch.run() {
                refused = Hint(text: SettingsKeys.failedUnknown, detail: error.localizedDescription)
            }
        }
    }

    func export(state: SettingsState) {
        let panel = NSSavePanel()
        panel.appearance = ForeignContent.panel
        panel.allowedContentTypes = [.zip]
        panel.nameFieldStringValue = exporter.fileName
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task {
            if await exporter.run(to: url) {
                state.notify("settings.toast.exportSaved")
            } else {
                state.notify("settings.toast.exportFailed", failed: true) { self.export(state: state) }
            }
        }
    }
}

struct AccountCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext

    var body: some View {
        VStack(spacing: 0) {
            FieldRow(label: appearance.text("settings.account.connected"), line: false) {
                SettingsValue(text: Text(verbatim: Self.connected(context, appearance: appearance)))
            }
            if let refused = context.account.refused {
                BlockNotice(kind: .failure, title: Text(verbatim: appearance.format("settings.failed.title", refused.line(appearance))))
                    .help(refused.detail ?? "")
            }
        }
    }

    @MainActor
    static func connected(_ context: SettingsContext, appearance: Appearance) -> String {
        let count = context.readings.filter { [.connected, .working, .failed, .connecting].contains($0.state) }.count
        switch count {
        case 0: return appearance.string("settings.identity.signOut.sub.none")
        case 1: return appearance.string("settings.account.connected.one")
        default: return appearance.format("settings.account.connected.other", Format.number(count))
        }
    }
}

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

enum AppRelaunch {
    @MainActor
    static func run() async -> (any Error)? {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        do {
            _ = try await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
        } catch {
            return error
        }
        NSApp.terminate(nil)
        return nil
    }
}
