import Chrome
import Core
import Design
import Draws
import SwiftUI

/// Right lane of the moodboard: the shown page and the chosen picture; text is written on the page itself.
struct BoardPanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    private static let columns = [0, 1, 2, 3, 4]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let page = draws.shownPage {
                pageBlock(page)
                if let id = draws.selection, let piece = page.pieces.first(where: { $0.id == id }) {
                    pieceBlock(piece, collage: page.isCollage)
                }
            }
        }
    }

    private func pageBlock(_ page: BoardPage) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            BlockHead(text: Text(verbatim: appearance.format("draws.board.page", String(draws.pageNumber(page.id)))))
            FieldRow(label: appearance.text("draws.board.arrangement"), line: false) {
                SegmentedControl(options: Self.columns.map { SegmentOption(id: $0, label: arrangement($0)) },
                                 selection: Binding(get: { page.columns }, set: { columns in draws.editPage(page.id) { $0.columns = columns } }))
                    .fixedSize()
            }
        }
    }

    private func arrangement(_ columns: Int) -> Text {
        columns == 0 ? appearance.text("draws.board.collage") : Text(verbatim: appearance.format("draws.board.grid", String(columns)))
    }

    private func pieceBlock(_ piece: BoardPiece, collage: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            BlockHead(key: "draws.board.picture")
            FieldRow(label: appearance.text("draws.board.outline")) {
                ToggleSwitch(isOn: Binding(get: { piece.outline }, set: { on in draws.editPiece(piece.id) { $0.outline = on } }),
                             labelKey: "draws.board.outline")
            }
            if collage {
                FieldRow(label: appearance.text("draws.board.follow")) {
                    ToggleSwitch(isOn: Binding(get: { piece.height == nil }, set: { on in
                        let share = draws.boardGeometry
                        draws.editPiece(piece.id) { $0.height = on ? nil : $0.width * share.content.width / share.content.height * Tokens.Ratio.pictureAspect }
                    }), labelKey: "draws.board.follow")
                }
            }
            FieldRow(label: appearance.text("draws.board.turn")) {
                HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                    SymbolButton(help: appearance.string("draws.board.turn"), glyph: .turn) { draws.editPiece(piece.id) { $0.turn = ($0.turn + 90) % 360 } }
                    SymbolButton(help: appearance.string("draws.board.mirror"), glyph: .mirror) { draws.editPiece(piece.id) { $0.mirrored.toggle() } }
                }
            }
            FieldRow(label: Text(verbatim: ""), sub: appearance.text("draws.board.picture.hint"), line: false) { EmptyView() }
        }
    }
}
