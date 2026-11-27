import AppKit
import Chrome
import Draws
import Shell
import SwiftUI

struct BoardCheckBlock: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var images: [BoardPiece] = []
    @State private var fonts: [String] = []
    @State private var checked = false

    var body: some View {
        LaneSection(id: "draws.board.check", title: appearance.string("draws.board.check"),
                    detail: checked ? Text(verbatim: String(images.count + fonts.count)) : nil) {
            if !checked {
                ContentPlaceholder(loading: appearance.text("draws.board.checking"))
            } else if images.isEmpty && fonts.isEmpty {
                BlockNote(text: appearance.text("draws.board.checked"))
            }
            ForEach(images) { piece in
                TreeLine(level: 0, glyph: .alert, label: Text(verbatim: appearance.format("draws.board.missing", (piece.path as NSString).lastPathComponent)),
                         action: { show(piece) }) { EmptyView() }
            }
            ForEach(fonts, id: \.self) { family in
                TreeLine(level: 0, glyph: .alert, label: Text(verbatim: appearance.format("draws.board.fontMissing", family))) { EmptyView() }
            }
        }
        .task(id: draws.board) { await check() }
    }

    private func check() async {
        var lost: [BoardPiece] = []
        for page in draws.board.pages {
            for piece in page.pieces where !piece.path.isEmpty {
                if await draws.load(piece.path) == nil { lost.append(piece) }
            }
        }
        images = lost
        fonts = draws.boardSetup.fonts.values.filter { !$0.installed }.map(\.family)
        .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        checked = true
    }

    private func show(_ piece: BoardPiece) {
        guard let page = draws.board.pages.first(where: { $0.pieces.contains { $0.id == piece.id } }) else { return }
        draws.boardPage = page.id
        draws.selection = piece.id
    }
}
