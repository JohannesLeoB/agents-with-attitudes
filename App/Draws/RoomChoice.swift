import AppKit
import Chrome
import Core
import Design
import Draws
import SwiftUI
import UniformTypeIdentifiers

struct RoomChoice: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var open = false
    @State private var sourceAnchor = AnchorBox()

    var body: some View {
        let room = draws.room
        FoldSection(text: appearance.text("draws.room"), detail: appearance.text(room.kind.key), open: open, inset: Raster.listInset,
                    toggle: { withAnimation(appearance.ease(Tokens.Duration.expand)) { open.toggle() } }) {
            FieldRow(label: appearance.text("draws.room.source")) {
                ChoiceButton(label: appearance.text(room.kind.key), entries: {
                    RoomKind.allCases.map { kind in
                        .row(MenuItem(id: kind.id, label: appearance.text(kind.key), checked: kind == room.kind) { draws.setRoom(kind) })
                    }
                }, anchor: sourceAnchor)
            }
            switch room.kind {
            case .photo:
                let name = room.photo.isEmpty ? appearance.string("draws.room.choose") : (room.photo as NSString).lastPathComponent
                FieldRow(label: appearance.text("draws.room.photo"), line: false) {
                    TextButton(label: Text(verbatim: name), size: .compact, truncates: true, action: choose)
                        .help(Text(verbatim: room.photo.isEmpty ? name : room.photo))
                        .opacity(!room.photo.isEmpty && draws.photo == nil ? Tokens.Opacity.settled : 1)
                }
                if draws.photoMissing {
                    Notice(kind: .warning, title: appearance.text("draws.room.photoMissing"), text: Text(verbatim: room.photo)) {
                        TextButton(label: appearance.text("draws.room.findPhoto"), kind: .neutral, action: choose)
                    }
                }
            case .free:
                ForEach(RoomMeasure.allCases) { measure in
                    FieldRow(label: appearance.text(measure.key), line: measure != RoomMeasure.allCases.last) {
                        InputField(text: binding(measure), placeholder: appearance.text("draws.room.open"), labelKey: measure.key)
                            .monospacedDigit()
                            .frame(maxWidth: CGFloat(Tokens.Size.numberFieldWidth))
                        appearance.text("draws.unit.mm")
                            .designText(\.inkTertiary, Tokens.TextStyle.caption)
                            .fixedSize()
                        if room[measure] != nil {
                            let shown = DrawsText.origin(room.origin(of: measure))
                            CertaintyDot(level: shown.level, label: appearance.text(shown.key))
                        }
                    }
                }
            case .none:
                EmptyView()
            }
        }
    }

    private func binding(_ measure: RoomMeasure) -> Binding<String> {
        Binding(get: { draws.room[measure].map(String.init) ?? "" }, set: { text in
            let digits = text.filter(\.isNumber)
            draws.set(measure, digits.isEmpty ? nil : Int(digits))
        })
    }

    private func choose() {
        guard let url = FilePick.file([.image], from: draws.projectFolder) else { return }
        draws.usePhoto(url)
    }
}
