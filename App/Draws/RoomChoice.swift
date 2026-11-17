import AppKit
import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI
import UniformTypeIdentifiers

struct RoomChoice: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        let room = draws.room
        SectionHead(text: appearance.text("draws.room"))
            .padding(.horizontal, Raster.listInset)
        FieldRow(label: appearance.text("draws.room.source")) {
            SegmentedControl(options: RoomKind.allCases.map { SegmentOption(id: $0, label: appearance.text($0.key)) },
                             selection: Binding(get: { draws.room.kind }, set: { draws.setRoom($0) }))
                .fixedSize()
        }
        switch room.kind {
        case .photo:
            let name = room.photo.isEmpty ? appearance.string("draws.room.choose") : (room.photo as NSString).lastPathComponent
            FieldRow(label: appearance.text("draws.room.photo"), line: false) {
                TextButton(label: Text(verbatim: name), truncates: true, action: choose)
                    .help(Text(verbatim: room.photo.isEmpty ? name : room.photo))
                    .opacity(!room.photo.isEmpty && draws.photo == nil ? Tokens.Opacity.disabled : 1)
            }
        case .free:
            ForEach(RoomMeasure.allCases) { measure in
                FieldRow(label: appearance.text(measure.key), line: measure != RoomMeasure.allCases.last) {
                    InputField(text: binding(measure), placeholder: appearance.text("draws.room.open"), labelKey: measure.key)
                        .monospacedDigit()
                        .frame(maxWidth: CGFloat(Tokens.Size.inspectorLabelWidth))
                    appearance.text("draws.unit.mm")
                        .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    if room.measured {
                        CertaintyDot(level: .sure, label: appearance.text(DrawsText.certaintyKey(.sure)))
                    }
                }
            }
        case .none:
            EmptyView()
        }
    }

    private func binding(_ measure: RoomMeasure) -> Binding<String> {
        Binding(get: { draws.room[measure].map(String.init) ?? "" }, set: { text in
            let digits = text.filter(\.isNumber)
            draws.set(measure, digits.isEmpty ? nil : Int(digits))
        })
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]
        panel.directoryURL = draws.projectFolder
        guard panel.runModal() == .OK, let url = panel.url else { return }
        draws.usePhoto(url)
    }
}
