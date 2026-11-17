import AppKit
import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct EditionDeck: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        CardDeck(entries: draws.others.map(entry), help: help, menu: { menu(for: $0.id) }, pick: { draws.select($0.id) }) { named in
            EditionHead(draws: draws, named: named, menu: draws.currentID.map(menu) ?? [])
        } glyph: { open in
            StackGlyph(open: open, flap: false)
        }
    }

    private func menu(for id: String) -> [MenuEntry] {
        [
            .row(MenuItem(id: "edition.new", label: appearance.text("draws.edition.new")) { draws.add() }),
            .row(MenuItem(id: "edition.clone", label: appearance.text("draws.edition.clone")) { draws.clone(id) }),
        ]
    }

    private func entry(_ edition: Edition) -> DeckEntry {
        let name = appearance.format("draws.edition.name", edition.letter) + " · " + appearance.string(edition.stage.key)
        let meta = DrawsText.meta(count: draws.segmentCount(of: edition), total: draws.total(of: edition), appearance)
        return DeckEntry(id: edition.id, mark: edition.letter, name: name, help: name + " · " + meta, alert: false, alertHint: "",
                         menuTitle: appearance.string("draws.deck.menu"))
    }

    private func help(_ open: Bool, _ waiting: [DeckEntry]) -> String {
        appearance.string(open ? "draws.deck.hide" : "draws.deck.show")
    }
}

struct EditionHead: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let named: Bool
    let menu: [MenuEntry]
    @State private var hovering = false
    @State private var anchor = AnchorBox()

    var body: some View {
        let side = CGFloat(Tokens.Size.symbolSize)
        let ink = appearance.color(\.ink)
        let edition = draws.current
        let letter = edition?.letter ?? ""
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Button(action: { draws.add() }) {
                DeckLine(trailing: 0) {
                    Glyph(.compose)
                        .frame(width: side, height: side)
                        .background(Circle().fill(hovering ? appearance.color(\.hover) : Color.clear))
                        .ring(Circle(), hovering ? appearance.color(\.inkTertiary) : ink.opacity(Tokens.Opacity.ringOnMark))
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(verbatim: appearance.format("draws.edition.name", letter))
                            .typeStyle(Tokens.TextStyle.bodyEmphasis)
                            .lineLimit(1)
                        Text(verbatim: DrawsText.meta(count: draws.segments.count, total: draws.total, appearance))
                            .typeStyle(Tokens.TextStyle.caption)
                            .foregroundStyle(appearance.color(\.inkTertiary))
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(ink)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle(scale: Tokens.Scale.pressTile))
            .help(appearance.text("draws.edition.new"))
            .onHover { hovering = $0 }
            .layoutPriority(1)
            Spacer(minLength: 0)
            StageChip(label: appearance.text((edition?.stage ?? .planning).key), inverted: true)
                .opacity(named ? 1 : 0)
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
        .accessibilityAction(named: appearance.text("draws.deck.menu")) { anchor.showMenu(menu) }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
    }
}
