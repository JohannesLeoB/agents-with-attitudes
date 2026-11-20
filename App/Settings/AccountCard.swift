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
                BlockNotice(kind: .failure, title: Text(verbatim: appearance.format("settings.failed.title", refused.line(appearance))))
                    .help(refused.detail ?? "")
            }
        }
    }

    @MainActor
    static func connected(_ context: SettingsContext, appearance: Appearance) -> String {
        let count = context.readings.filter { [.connected, .working, .failed, .connecting].contains($0.state) }.count
        return count == 0 ? appearance.string("settings.identity.signOut.sub.none") : appearance.count("settings.account.integrations", count)
    }
}
