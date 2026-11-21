import Chrome
import Core
import Design
import Draws
import SwiftUI

/// Right lane of the moodboard: document lines, the shown page and the chosen picture.
struct BoardPanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var room = ""
    @State private var client = ""
    @State private var footer = ""
    @State private var number = ""
    @State private var heading = ""
    @State private var topic = ""
    @State private var lines: [String] = []

    private static let lineKeys = ["draws.board.line.use", "draws.board.line.product", "draws.board.line.material"]
    private static let columns = [0, 1, 2, 3, 4]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            document
            if let page = draws.shownPage {
                pageBlock(page)
                if let id = draws.selection, let piece = page.pieces.first(where: { $0.id == id }) {
                    pieceBlock(piece, collage: page.isCollage)
                }
            }
        }
        .onChange(of: draws.board, initial: true) { _, board in
            room = board.room
            client = board.client
            footer = board.footer
            number = board.number
        }
    }

    private var document: some View {
        VStack(alignment: .leading, spacing: 0) {
            BlockHead(key: "draws.board.document")
            line("draws.board.room", $room) { text in draws.editBoard { $0.room = text } }
            line("draws.board.client", $client) { text in draws.editBoard { $0.client = text } }
            line("draws.board.footer", $footer) { text in draws.editBoard { $0.footer = text } }
            line("draws.board.number", $number) { text in draws.editBoard { $0.number = text } }
            FieldRow(label: appearance.text("draws.board.date"), line: false) {
                DatePicker(selection: Binding(get: { draws.board.date ?? Date() }, set: { date in draws.editBoard(key: "date") { $0.date = date } }),
                           displayedComponents: .date) { EmptyView() }
                    .labelsHidden()
                    .datePickerStyle(.field)
            }
        }
    }

    private func pageBlock(_ page: BoardPage) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            BlockHead(text: Text(verbatim: appearance.format("draws.board.page", String(draws.pageNumber(page.id)))))
            line("draws.board.heading", $heading) { text in draws.editPage(page.id) { $0.heading = text } }
            line("draws.board.topic", $topic) { text in draws.editPage(page.id) { $0.topic = text } }
            FieldRow(label: appearance.text("draws.board.arrangement"), line: false) {
                SegmentedControl(options: Self.columns.map { SegmentOption(id: $0, label: arrangement($0)) },
                                 selection: Binding(get: { page.columns }, set: { columns in draws.editPage(page.id) { $0.columns = columns } }))
                    .fixedSize()
            }
        }
        .onChange(of: page, initial: true) { _, now in
            heading = now.heading
            topic = now.topic
        }
    }

    private func arrangement(_ columns: Int) -> Text {
        columns == 0 ? appearance.text("draws.board.collage") : Text(verbatim: appearance.format("draws.board.grid", String(columns)))
    }

    private func pieceBlock(_ piece: BoardPiece, collage: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            BlockHead(key: "draws.board.picture")
            ForEach(Self.lineKeys.indices, id: \.self) { index in
                FieldRow(label: appearance.text(Self.lineKeys[index])) {
                    ValueField(text: Binding(get: { lines.indices.contains(index) ? lines[index] : "" }, set: { text in
                        while lines.count <= index { lines.append("") }
                        lines[index] = text
                    }), labelKey: Self.lineKeys[index]) {
                        let kept = lines
                        draws.editPiece(piece.id) { $0.lines = kept }
                    }
                }
            }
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
            FieldRow(label: Text(verbatim: ""), sub: appearance.text("draws.board.crop.hint"), line: false) {
                TextButton(label: appearance.text("draws.sketch.remove"), kind: .signal, size: .compact) { draws.removePiece(piece.id) }
            }
        }
        .onChange(of: piece.lines, initial: true) { _, now in lines = now }
    }

    private func line(_ key: String, _ text: Binding<String>, keep: @escaping (String) -> Void) -> some View {
        FieldRow(label: appearance.text(key)) {
            ValueField(text: text, labelKey: key) { keep(text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)) }
        }
    }
}
