import AppKit
import Assistant
import Chrome
import Core
import Hub
import Observation
import SwiftUI

struct PlacesCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext

    private var earth: EarthPlace { context.earth }

    var body: some View {
        VStack(spacing: 0) {
            BlockNote(text: appearance.text("settings.places.note"))
            LinkStateRows(face: LinkFace(state: earth.state, reason: appearance.string("settings.places.missing"),
                                         fixKey: "settings.projectFolder.choose", fix: { earth.choose(state: context.state, chat: context.chat) }))
            FieldRow(label: appearance.text("settings.places.earth"), sub: Text(verbatim: earth.folder.path)) {
                ValueText(text: Text(verbatim: earth.folder.lastPathComponent), tone: \.inkSecondary)
            }
            SupplyBlock(rows: [SupplyRow(id: "earth.files", label: appearance.text("settings.socket.files"),
                                         sub: earth.reachable ? nil : appearance.text("settings.places.missing"), on: earth.reachable,
                                         fixed: appearance.text(CadenceChoice.manual.key))])
            UsedByBlock(uses: context.earthUses(appearance: appearance))
        }
    }
}
