import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct EditorDeck: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        let editor = draws.editor
        let main = EditorAction.main(of: editor)
        CardDeck(entries: EditorKind.allCases.filter { $0 != editor && $0 != .render }.map(entry), help: help, pick: pick) { named in
            DeckHead(glyph: main?.glyph ?? DrawsIcon.editor(editor), label: appearance.text(main?.key ?? editor.key),
                     meta: main == nil ? nil : appearance.string(editor.key), named: named) {
                main?.run(draws)
            }
            .disabled(main.map { !$0.ready(draws) } ?? false)
        } glyph: { open in
            StackGlyph(open: open, flap: false)
        }
    }

    private func entry(_ kind: EditorKind) -> DeckEntry {
        DeckEntry(id: kind.rawValue, mark: .icon(DrawsIcon.editor(kind)), name: appearance.string(kind.key),
                  help: appearance.string(kind.subtitleKey), alert: false, alertHint: "", menuTitle: appearance.string("draws.editors"))
    }

    private func pick(_ entry: DeckEntry) {
        guard let kind = EditorKind(rawValue: entry.id) else { return }
        draws.editor = kind
    }

    private func help(_ open: Bool, _ waiting: [DeckEntry]) -> String {
        appearance.string(open ? "draws.deck.hide" : "draws.deck.show")
    }
}

@MainActor
struct EditorAction {
    let key: String
    let glyph: Icon
    let ready: (DrawsState) -> Bool
    let run: (DrawsState) -> Void

    static func main(of editor: EditorKind) -> EditorAction? {
        switch editor {
        case .configurator:
            EditorAction(key: "draws.zone.add", glyph: .plus, ready: { $0.current != nil }, run: { $0.addZone() })
        case .plan:
            EditorAction(key: "draws.compile.pdf", glyph: .doc, ready: { $0.canFile && $0.planReady && !$0.filing }, run: { PlanExport.file($0) })
        case .files:
            EditorAction(key: "draws.files.new", glyph: .plus, ready: { _ in true }, run: { $0.newWork() })
        case .draw, .board, .render:
            nil
        }
    }
}
