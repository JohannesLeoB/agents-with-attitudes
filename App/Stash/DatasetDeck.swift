import AppKit
import Chrome
import Core
import Design
import Shell
import Stash
import SwiftUI

struct DatasetDeck: View {
    let shelf: DatasetShelf
    let areas: AreaBoard
    let openSettings: () -> Void
    let openConnections: () -> Void
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @State private var sourceURLs: [URL]?
    @State private var cassetteURLs: [URL]?
    @State private var made: String?
    @State private var airtable = false

    var body: some View {
        CardDeck(entries: shelf.others.map(entry), help: help, menu: { _ in menu }, pick: { shelf.choose($0.id) }) { named in
            if let media = shelf.currentMedia {
                DeckHead(glyph: .folder, label: appearance.text("stash.media.deck.finder"), meta: shelf.dataset.name, named: named, menu: menu,
                         menuTitle: appearance.string("stash.deck.menu")) {
                    NSWorkspace.shared.open(media.root?.url ?? URL(fileURLWithPath: media.folder.path))
                }
            } else {
                DeckHead(glyph: .compose, label: appearance.text("stash.deck.newItem"), meta: shelf.dataset.name, named: named,
                         shortcut: KeyboardShortcut("n"), menu: menu,
                         menuTitle: appearance.string("stash.deck.menu")) { shelf.current.addItem(named: appearance.string("stash.item.new")) }
            }
        } glyph: { open in
            StackGlyph(open: open, flap: false)
        }
        .sheet(isPresented: Binding(get: { sourceURLs != nil }, set: { if !$0 { sourceURLs = nil } })) {
            SourceSetupView(shelf: shelf, urls: sourceURLs ?? [], title: appearance.string("stash.source.newTitle")) { sourceURLs = nil }
        }
        .sheet(isPresented: Binding(get: { cassetteURLs != nil }, set: { if !$0 { cassetteURLs = nil } })) {
            SourceSetupView(title: appearance.string("stash.area.fromKassette.title"), urls: cassetteURLs ?? [], commit: { inventory, table, mapping, name in
                let created = try areas.create(from: inventory, table: table, mapping: mapping, name: name)
                made = created?.id
                return created?.result
            }, close: {
                cassetteURLs = nil
                if let made { desk?.select(made) }
                made = nil
            })
        }
        .sheet(isPresented: $airtable) {
            AirtablePickSheet(shelf: shelf, ports: AirtablePickSheet.ports(shelf), openConnections: {
                airtable = false
                openConnections()
            }) { airtable = false }
        }
    }

    private var menu: [MenuEntry] {
        [
            .row(MenuItem(id: "dataset.new", label: appearance.text("stash.deck.newDataset")) {
                do { try shelf.create(name: shelf.freeName(appearance.string("stash.dataset.defaultName"))) } catch { shelf.current.app.fail(error) }
            }),
            .row(MenuItem(id: "dataset.fromSource", label: appearance.text("stash.dataset.fromSource")) { sourceURLs = SourceSetupView.pick(title: appearance.string("stash.source.newTitle"), message: appearance.string("stash.source.pickMessage")) }),
            .row(MenuItem(id: "dataset.fromAirtable", label: appearance.text("stash.deck.fromAirtable")) { airtable = true }),
            .row(MenuItem(id: "dataset.fromFolder", label: appearance.text("stash.dataset.fromFolder")) {
                if let url = MediaFolderPicker.pick(appearance) {
                    do { try shelf.connect(folder: url) } catch { shelf.current.app.fail(error) }
                }
            }),
            .separator(id: "area.separator"),
            .row(MenuItem(id: "area.new", label: appearance.text("stash.area.new")) { createArea() }),
            .row(MenuItem(id: "area.fromKassette", label: appearance.text("stash.area.fromKassette")) {
                cassetteURLs = SourceSetupView.pick(folder: EarthFolderStore.cassettes, title: appearance.string("stash.area.fromKassette.title"),
                                                     message: appearance.string("stash.source.pickMessage"))
            }),
            .separator(id: "settings.separator"),
            .row(MenuItem(id: "area.settings", label: appearance.text("shell.menu.settings")) { openSettings() }),
        ]
    }

    private func createArea() {
        do {
            let id = try areas.create(title: areas.freeTitle(appearance.string("stash.area.newTitle")))
            desk?.select(id)
        } catch { shelf.current.app.fail(error) }
    }

    private func entry(_ dataset: Dataset) -> DeckEntry {
        let alert = shelf.alerting(dataset.id)
        return DeckEntry(id: dataset.id, mark: .text(dataset.mark), name: dataset.name, help: dataset.name, alert: alert,
                         alertHint: alert ? shelf.hint(dataset.id, appearance) ?? "" : "", menuTitle: appearance.string("stash.deck.menu"))
    }

    private func help(_ open: Bool, _ waiting: [DeckEntry]) -> String {
        if open { return appearance.string("stash.deck.hide") }
        if waiting.isEmpty { return appearance.string("stash.deck.show") }
        return appearance.format("stash.deck.showWaiting", ListFormatter.localizedString(byJoining: waiting.map(\.name)))
    }
}
