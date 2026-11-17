import AppKit
import Chrome
import Core
import Design
import Stash
import SwiftUI

struct PackBlock: View {
    @Environment(\.appearance) private var appearance
    let packs: [PackInfo]

    var body: some View {
        BlockHead(key: "settings.packs.head")
        if packs.isEmpty {
            BlockNote(text: appearance.text("settings.packs.none"))
        } else {
            ForEach(packs) { pack in
                SettingsRow(label: Text(verbatim: pack.title), sub: Text(verbatim: line(pack))) {
                    TextButton(label: appearance.text("settings.finder"), kind: .neutral) {
                        NSWorkspace.shared.activateFileViewerSelecting([pack.folder])
                    }
                }
            }
            BlockNote(text: appearance.text("settings.packs.note"))
        }
    }

    private func line(_ pack: PackInfo) -> String {
        var parts = [appearance.format("settings.packs.line", pack.version, Format.number(pack.fields), Format.number(pack.rules))]
        if !pack.vehicles.isEmpty {
            parts.append(appearance.format("settings.packs.vehicles", pack.vehicles.joined(separator: ", ")))
        }
        if !pack.unreadable.isEmpty {
            parts.append(appearance.format("settings.packs.unreadable", pack.unreadable.joined(separator: ", ")))
        }
        return parts.joined(separator: " \u{00B7} ")
    }
}
