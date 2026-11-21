import Chrome
import Core
import Design
import Draws
import SwiftUI

/// Right lane while a master is edited: its name and start values, the chosen field, and where it is kept.
struct MasterPanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let master: Master
    @State private var name = ""
    @State private var heading = ""
    @State private var topic = ""
    @State private var size = ""
    @State private var x = ""
    @State private var y = ""
    @State private var width = ""

    private static let columns = [0, 1, 2, 3, 4]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BlockHead(key: "draws.board.master")
            if !draws.mastersKept {
                FieldRow(label: Text(verbatim: ""), sub: appearance.text("draws.board.master.unkept"), line: false) { EmptyView() }
            }
            row("draws.board.master.name", $name) { text in draws.editMaster(master.id) { $0.name = text } }
            if master.id != draws.boardSetup.cover {
                row("draws.board.field.heading", $heading) { text in draws.editMaster(master.id) { $0.heading = text } }
                row("draws.board.field.topic", $topic) { text in draws.editMaster(master.id) { $0.topic = text } }
                FieldRow(label: appearance.text("draws.board.arrangement"), line: false) {
                    SegmentedControl(options: Self.columns.map { SegmentOption(id: $0, label: arrangement($0)) },
                                     selection: Binding(get: { master.columns }, set: { columns in draws.editMaster(master.id) { $0.columns = columns } }))
                        .fixedSize()
                }
            }
            if let id = draws.selection, let field = master.fields.first(where: { $0.id == id }) {
                fieldBlock(field)
            }
        }
        .onChange(of: master, initial: true) { _, now in
            name = now.name
            heading = now.heading
            topic = now.topic
        }
    }

    private func arrangement(_ columns: Int) -> Text {
        columns == 0 ? appearance.text("draws.board.collage") : Text(verbatim: appearance.format("draws.board.grid", String(columns)))
    }

    private func fieldBlock(_ field: MasterField) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            BlockHead(key: "draws.board.master.field")
            number("draws.board.master.size", $size) { value in draws.editField(field.id) { $0.size = value } }
            number("draws.board.master.x", $x) { value in draws.editField(field.id) { $0.x = value } }
            number("draws.board.master.y", $y) { value in draws.editField(field.id) { $0.y = value } }
            number("draws.board.master.width", $width) { value in draws.editField(field.id) { $0.width = value } }
            FieldRow(label: appearance.text("draws.board.master.align")) {
                SegmentedControl(options: MasterField.Align.allCases.map { SegmentOption(id: $0, label: appearance.text("draws.board.master.align." + $0.rawValue)) },
                                 selection: Binding(get: { field.align }, set: { align in draws.editField(field.id) { $0.align = align } }))
                    .fixedSize()
            }
            FieldRow(label: appearance.text("draws.board.master.role")) {
                SegmentedControl(options: MasterField.Role.allCases.map { SegmentOption(id: $0, label: appearance.text("draws.board.master.role." + $0.rawValue)) },
                                 selection: Binding(get: { field.role }, set: { role in draws.editField(field.id) { $0.role = role } }))
                    .fixedSize()
            }
            FieldRow(label: appearance.text("draws.board.master.upper")) {
                ToggleSwitch(isOn: Binding(get: { field.upper }, set: { on in draws.editField(field.id) { $0.upper = on } }), labelKey: "draws.board.master.upper")
            }
            FieldRow(label: Text(verbatim: ""), sub: appearance.text("draws.board.master.hint"), line: false) {
                TextButton(label: appearance.text("draws.sketch.remove"), kind: .signal, size: .compact) { draws.removeField(field.id) }
            }
        }
        .onChange(of: field, initial: true) { _, now in
            size = Format.number(Int(now.size.rounded()))
            x = Format.number(Int(now.x.rounded()))
            y = Format.number(Int(now.y.rounded()))
            width = Format.number(Int(now.width.rounded()))
        }
    }

    private func row(_ key: String, _ text: Binding<String>, keep: @escaping (String) -> Void) -> some View {
        FieldRow(label: appearance.text(key)) {
            ValueField(text: text, labelKey: key) { keep(text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)) }
        }
    }

    private func number(_ key: String, _ text: Binding<String>, keep: @escaping (Double) -> Void) -> some View {
        FieldRow(label: appearance.text(key)) {
            ValueField(text: text, labelKey: key) {
                if let value = Double(text.wrappedValue.filter { $0.isNumber || $0 == "," || $0 == "." }.replacingOccurrences(of: ",", with: ".")) { keep(value) }
            }
            .monospacedDigit()
        }
    }
}
