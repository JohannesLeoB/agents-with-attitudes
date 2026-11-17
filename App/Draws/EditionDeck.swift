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
        CardDeck(entries: draws.others.map(entry) + draws.clouded.map(cloud), help: help, menu: { $0.faint ? [] : menu(for: $0.id) },
                 pick: { draws.select($0.id) }) { named in
            DeckHead(glyph: .compose, label: appearance.text("draws.edition.new"), meta: current, named: named, menu: draws.currentID.map(menu) ?? [],
                     menuTitle: appearance.string("draws.deck.menu")) { draws.add() } trailing: {
                if let edition = draws.current {
                    StageChip(label: appearance.text(edition.stage.key), inverted: true)
                }
            }
        } glyph: { open in
            StackGlyph(open: open, flap: false)
        }
    }

    private var current: String? {
        draws.current.map {
            appearance.format("draws.edition.name", $0.letter) + " · "
                + DrawsText.meta(count: draws.segmentCount(of: $0), total: draws.total(of: $0), appearance)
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
        return DeckEntry(id: edition.id, mark: .text(edition.letter), name: name, help: name + " · " + meta, alert: false, alertHint: "",
                         menuTitle: appearance.string("draws.deck.menu"))
    }

    private func cloud(_ letter: String) -> DeckEntry {
        let name = appearance.format("draws.edition.name", letter) + " · " + appearance.string("draws.edition.cloud")
        return DeckEntry(id: "cloud." + letter, mark: .text(letter), name: name, help: name, alert: false, alertHint: "",
                         menuTitle: appearance.string("draws.deck.menu"), faint: true)
    }

    private func help(_ open: Bool, _ waiting: [DeckEntry]) -> String {
        appearance.string(open ? "draws.deck.hide" : "draws.deck.show")
    }
}
