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
        ForEach(RoomKind.allCases) { kind in
            LaneRow(glyph: glyph(kind), label: appearance.text(kind.key), selected: room.kind == kind) {
                draws.setRoom(kind)
            }
        }
        switch room.kind {
        case .photo:
            let name = room.photo.isEmpty ? appearance.string("draws.room.choose") : (room.photo as NSString).lastPathComponent
            LaneRow(glyph: .folder, label: Text(verbatim: name), selected: false, action: choose)
                .help(Text(verbatim: room.photo.isEmpty ? name : room.photo))
                .opacity(!room.photo.isEmpty && draws.photo == nil ? Tokens.Opacity.disabled : 1)
        case .free:
            HStack(spacing: Raster.gap) {
                ForEach(RoomMeasure.allCases) { measure in
                    InputField(text: binding(measure), placeholder: appearance.text(measure.key), labelKey: measure.key)
                        .monospacedDigit()
                }
                appearance.text("draws.unit.mm")
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                if room.measured {
                    CertaintyDot(level: .sure, label: appearance.text(DrawsText.certaintyKey(.sure)))
                }
            }
            .padding(.horizontal, Raster.rowInset)
            .frame(height: Raster.row)
        case .none:
            EmptyView()
        }
    }

    private func glyph(_ kind: RoomKind) -> Icon {
        switch kind {
        case .none: .minus
        case .photo: .attach
        case .free: .measure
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
