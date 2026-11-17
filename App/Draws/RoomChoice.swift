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
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            SectionMark(label: appearance.text("draws.room"))
            SegmentedControl(options: RoomKind.allCases.map { SegmentOption(id: $0, label: appearance.text($0.key)) },
                             selection: Binding(get: { draws.room.kind }, set: { draws.setRoom($0) }))
            switch room.kind {
            case .photo:
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    TextButton(label: appearance.text("draws.room.choose"), kind: .quiet, size: .compact, action: choose) {
                        Glyph(.folder)
                    }
                    if !room.photo.isEmpty {
                        let name = (room.photo as NSString).lastPathComponent
                        Text(verbatim: name)
                            .designText(draws.photo == nil ? \.inkTertiary : \.inkSecondary, size: Tokens.TextSize.small)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(Text(verbatim: room.photo))
                    }
                }
                if !room.photo.isEmpty {
                    HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                        appearance.text("draws.underlay")
                            .designText(\.inkTertiary, size: Tokens.TextSize.small)
                        Spacer(minLength: 0)
                        ToggleSwitch(isOn: Binding(get: { draws.underlay }, set: { draws.underlay = $0 }), labelKey: "draws.underlay")
                    }
                }
            case .free:
                HStack(spacing: CGFloat(Tokens.Spacing.step6)) {
                    ForEach(RoomMeasure.allCases) { measure in
                        InputField(text: binding(measure), placeholder: appearance.text(measure.key), labelKey: measure.key)
                            .monospacedDigit()
                    }
                    appearance.text("draws.unit.mm")
                        .designText(\.inkTertiary, size: Tokens.TextSize.small)
                }
                if room.measured {
                    CertaintyDot(level: .sure, label: appearance.text(InspectorLane.certaintyKey(.sure)))
                }
            case .none:
                EmptyView()
            }
            appearance.text("draws.room.survey")
                .designText(\.inkTertiary, size: Tokens.TextSize.small)
                .fixedSize(horizontal: false, vertical: true)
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
