import AppKit
import Chrome
import Core
import Design
import Hub
import Observation
import Shell
import SwiftUI
import UniformTypeIdentifiers

struct AccountCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext

    var body: some View {
        VStack(spacing: 0) {
            FieldRow(label: appearance.text("settings.account.connected"), line: false) {
                ValueText(text: Text(verbatim: Self.connected(context, appearance: appearance)))
            }
            if let refused = context.account.refused {
                BlockNotice(kind: .failure, title: Text(verbatim: appearance.format(ConnectorWords.failedTitle, refused.line(appearance))))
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
