import AppKit
import Chrome
import Design
import Shell
import Stash
import SwiftUI

struct DatasetDeck: View {
    let shelf: StashShelf
    @Environment(\.appearance) private var appearance
    @State private var sourceURLs: [URL]?

    var body: some View {
        CardDeck(entries: shelf.others.map(entry), help: help, menu: { _ in menu }, pick: { shelf.choose($0.id) }) { named in
            DatasetHead(name: shelf.dataset.name, named: named, menu: menu) { shelf.current.addItem() }
        } glyph: { open in
            StackGlyph(open: open, flap: false)
        }
        .sheet(isPresented: Binding(get: { sourceURLs != nil }, set: { if !$0 { sourceURLs = nil } })) {
            SourceSetupView(shelf: shelf, urls: sourceURLs ?? []) { sourceURLs = nil }
        }
    }

    private var menu: [MenuEntry] {
        [.row(MenuItem(id: "dataset.new", label: appearance.text("stash.deck.newDataset")) { shelf.create() }),
         .row(MenuItem(id: "dataset.fromSource", label: appearance.text("stash.deck.fromSource")) { sourceURLs = SourceSetupView.pick() })]
    }

    private func entry(_ dataset: StashDataset) -> DeckEntry {
        DeckEntry(id: dataset.id, mark: dataset.mark, name: dataset.name, help: dataset.name, alert: false, alertHint: "",
                  menuTitle: appearance.string("stash.deck.menu"))
    }

    private func help(_ open: Bool, _ waiting: [DeckEntry]) -> String {
        appearance.string(open ? "stash.deck.hide" : "stash.deck.show")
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
