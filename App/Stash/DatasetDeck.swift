import AppKit
import Chrome
import Design
import Shell
import Stash
import SwiftUI

struct DatasetDeck: View {
    let shelf: StashShelf
    let areas: AreaBoard
    let openSettings: () -> Void
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @State private var sourceURLs: [URL]?
    @State private var kassetteURLs: [URL]?
    @State private var made: String?
    @State private var airtable = false

    var body: some View {
        CardDeck(entries: shelf.others.map(entry), help: help, menu: { _ in menu }, pick: { shelf.choose($0.id) }) { named in
            DatasetHead(name: shelf.dataset.name, named: named, menu: menu) { shelf.current.addItem() }
        } glyph: { open in
            StackGlyph(open: open, flap: false)
        }
        .sheet(isPresented: Binding(get: { sourceURLs != nil }, set: { if !$0 { sourceURLs = nil } })) {
            SourceSetupView(shelf: shelf, urls: sourceURLs ?? []) { sourceURLs = nil }
        }
        .sheet(isPresented: Binding(get: { kassetteURLs != nil }, set: { if !$0 { kassetteURLs = nil } })) {
            SourceSetupView(title: appearance.string("stash.area.fromKassette.title"), urls: kassetteURLs ?? [], commit: { inventory, table, mapping, name in
                let created = areas.create(from: inventory, table: table, mapping: mapping, name: name)
                made = created?.id
                return created?.result
            }, close: {
                kassetteURLs = nil
                if let made { desk?.select(made) }
                made = nil
            })
        }
        .sheet(isPresented: $airtable) {
            AirtablePickSheet(shelf: shelf, ports: AirtablePickSheet.ports(shelf)) { airtable = false }
        }
    }

    private var menu: [MenuEntry] {
        var entries: [MenuEntry] = [
            .row(MenuItem(id: "dataset.new", label: appearance.text("stash.deck.newDataset")) { shelf.create() }),
            .row(MenuItem(id: "dataset.fromSource", label: appearance.text("stash.deck.fromSource")) { sourceURLs = SourceSetupView.pick() }),
        ]
        if !AirtablePickSheet.ports(shelf).isEmpty {
            entries.append(.row(MenuItem(id: "dataset.fromAirtable", label: appearance.text("stash.deck.fromAirtable")) { airtable = true }))
        }
        return entries + [
            .separator(id: "area.separator"),
            .row(MenuItem(id: "area.new", label: appearance.text("stash.area.new")) { createArea() }),
            .row(MenuItem(id: "area.fromKassette", label: appearance.text("stash.area.fromKassette")) {
                kassetteURLs = SourceSetupView.pick(folder: "Kassetten", title: appearance.string("stash.area.fromKassette.title"))
            }),
            .separator(id: "settings.separator"),
            .row(MenuItem(id: "area.settings", label: appearance.text("stash.deck.settings")) { openSettings() }),
        ]
    }

    private func createArea() {
        guard let id = areas.create(title: areas.freeTitle(appearance.string("stash.area.newTitle"))) else { return }
        desk?.select(id)
    }

    private func entry(_ dataset: StashDataset) -> DeckEntry {
        let alert = shelf.alerting(dataset.id)
        return DeckEntry(id: dataset.id, mark: dataset.mark, name: dataset.name, help: dataset.name, alert: alert,
                         alertHint: alert ? shelf.hint(dataset.id) ?? "" : "", menuTitle: appearance.string("stash.deck.menu"))
    }

    private func help(_ open: Bool, _ waiting: [DeckEntry]) -> String {
        if open { return appearance.string("stash.deck.hide") }
        if waiting.isEmpty { return appearance.string("stash.deck.show") }
        return appearance.format("stash.deck.showWaiting", ListFormatter.localizedString(byJoining: waiting.map(\.name)))
    }
}

struct DatasetHead: View {
    @Environment(\.appearance) private var appearance
    let name: String
    let named: Bool
    let menu: [MenuEntry]
    let action: () -> Void
    @State private var hovering = false
    @State private var anchor = AnchorBox()

    var body: some View {
        let side = CGFloat(Tokens.Size.symbolSize)
        let ink = appearance.color(\.ink)
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Button(action: action) {
                DeckLine(trailing: 0) {
                    Glyph(.compose)
                        .frame(width: side, height: side)
                        .background(Circle().fill(hovering ? appearance.color(\.hover) : Color.clear))
                        .ring(Circle(), hovering ? appearance.color(\.inkTertiary) : ink.opacity(Tokens.Opacity.ringOnMark))
                } label: {
                    appearance.text("stash.deck.newItem")
                        .typeStyle(Tokens.TextStyle.bodyEmphasis)
                        .lineLimit(1)
                }
                .foregroundStyle(ink)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle(scale: Tokens.Scale.pressTile))
            .help(appearance.text("stash.deck.newItem"))
            .onHover { hovering = $0 }
            .layoutPriority(1)
            Text(verbatim: name)
                .typeStyle(Tokens.TextStyle.caption)
                .foregroundStyle(ink)
                .lineLimit(1)
                .truncationMode(.tail)
                .opacity(named ? Tokens.Opacity.cardMeta : 0)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, Deck.toggleRoom)
                .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: Deck.row)
        .overlay {
            RightClickOverlay { point in
                MenuPanel.shared.show(entries: menu, anchor: .point(point), window: NSApp.keyWindow)
            }
        }
        .background(AnchorMarker(box: anchor))
        .accessibilityAction(named: appearance.text("stash.deck.newDataset")) { anchor.showMenu(menu) }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
    }
}
