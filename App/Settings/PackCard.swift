import AppKit
import Chrome
import Core
import Design
import Stash
import SwiftUI

struct PackCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    let id: String

    var body: some View {
        VStack(spacing: 0) {
            if let pack = context.packs.first(where: { $0.id == id }) {
                DetailGrid(items: items(pack))
            }
        }
        .onAppear { context.areas.refreshPacks() }
    }

    private func items(_ pack: PackInfo) -> [DetailGridItem] {
        var items = [fact("version", Text(verbatim: pack.version)),
                     fact("fields", Text(verbatim: Format.number(pack.fields))),
                     fact("rules", Text(verbatim: Format.number(pack.rules)))]
        if !pack.vehicles.isEmpty { items.append(fact("vehicles", Text(verbatim: pack.vehicles.joined(separator: ", ")))) }
        if !pack.unreadable.isEmpty { items.append(fact("unreadable", Text(verbatim: pack.unreadable.joined(separator: ", ")))) }
        items.append(fact("on", Text(verbatim: Self.switchedOn(pack, context: context, appearance: appearance))))
        return items
    }

    private func fact(_ name: String, _ value: Text) -> DetailGridItem {
        DetailGridItem(id: name, label: appearance.text("settings.pack." + name), value: value)
    }

    static func reveal(_ pack: PackInfo) {
        NSWorkspace.shared.activateFileViewerSelecting([pack.folder])
    }

    static func summary(_ pack: PackInfo, appearance: Appearance) -> String {
        appearance.format("settings.packs.line", pack.version, appearance.count("settings.packs.fields", pack.fields),
                          appearance.count("settings.packs.rules", pack.rules))
    }

    @MainActor
    static func switchedOn(_ pack: PackInfo, context: SettingsContext, appearance: Appearance) -> String {
        let key = pack.id.lowercased()
        let places = context.areas.ids.flatMap { area in
            (context.areas.shelves[area]?.datasets ?? []).filter { $0.packs.contains { $0.lowercased() == key } }.map { dataset in
                appearance.format("settings.pack.place", context.areas.title(area) ?? appearance.string(AreaCard.fallbackKey), dataset.name)
            }
        }
        return places.isEmpty ? appearance.string("settings.pack.on.none") : places.joined(separator: ", ")
    }
}
