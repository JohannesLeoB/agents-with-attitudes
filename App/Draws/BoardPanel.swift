import Chrome
import Design
import Draws
import SwiftUI

struct BoardPanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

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
        LaneSection(id: "draws.board.page", title: appearance.format("draws.board.page", String(draws.pageNumber(page.id)))) {
            ArrangementRow(choices: draws.boardSetup.gridColumns, columns: page.columns) { columns in draws.editPage(page.id) { $0.columns = columns } }
        }
    }

    private func pieceBlock(_ piece: BoardPiece, collage: Bool) -> some View {
        LaneSection(id: "draws.board.picture", title: appearance.string("draws.board.picture"), help: appearance.text("draws.board.picture.hint")) {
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
                    SymbolButton(help: appearance.string("draws.board.turn"), glyph: .turn) { draws.editPiece(piece.id) { $0.turn = QuarterTurn.after($0.turn) } }
                    SymbolButton(help: appearance.string("draws.board.mirror"), glyph: .mirror) { draws.editPiece(piece.id) { $0.mirrored.toggle() } }
                }
            }
        }
    }
}
