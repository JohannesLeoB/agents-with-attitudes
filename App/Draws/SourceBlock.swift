import AppKit
import Chrome
import Core
import Design
import Draws
import Project
import Shell
import SwiftUI

struct SourceBlock: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var addAnchor = AnchorBox()
    @State private var underlayAnchor = AnchorBox()
    @State private var stashing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch draws.editor {
            case .draw:
                FieldRow(label: appearance.text("draws.sketch.underlay")) {
                    ChoiceButton(label: underlayName, truncation: .middle, entries: { underlayEntries }, anchor: underlayAnchor)
                }
                if draws.underlayMissing, let underlay = draws.sketch.underlay {
                    Notice(kind: .warning, title: appearance.text("draws.sketch.underlay.missing"), text: Text(verbatim: underlay.path)) {
                        TextButton(label: appearance.text("draws.room.findPhoto"), kind: .neutral, action: findUnderlay)
                    }
                }
            case .board where draws.editingMaster == nil:
                FieldRow(label: appearance.text("draws.board.add")) {
                    ChoiceButton(label: appearance.text("draws.board.add.choose"), entries: { addEntries }, anchor: addAnchor)
                }
            case .compare:
                FieldRow(label: appearance.text("draws.overlay.plans")) {
                    TextButton(label: appearance.text("draws.overlay.choose.short"), size: .compact, pressed: false) {
                        OverlaySheet.choose(draws, appearance)
                    }
                    .help(appearance.text("draws.overlay"))
                }
            case .configurator:
                RoomChoice(draws: draws)
            case .board, .plan, .render, .files:
                EmptyView()
            }
        }
        .sheet(isPresented: $stashing) { BoardStash(draws: draws) { stashing = false } }
    }

    private var underlayName: Text {
        guard let underlay = draws.sketch.underlay else { return appearance.text("draws.sketch.underlay.choose") }
        return Text(verbatim: (underlay.path as NSString).lastPathComponent)
    }

    private var underlayEntries: [MenuEntry] {
        var entries: [MenuEntry] = [.row(MenuItem(id: "underlay.choose", label: appearance.text("draws.sketch.underlay.choose")) { chooseUnderlay() })]
        if draws.sketch.underlay != nil {
            entries.append(.separator(id: "underlay.line"))
            entries.append(.row(MenuItem(id: "underlay.remove", label: appearance.text("draws.sketch.underlay.remove"), danger: true) {
                draws.removeUnderlay()
            }))
        }
        return entries
    }

    private func chooseUnderlay() {
        guard let url = FilePick.file([.image, .pdf], from: draws.projectFolder ?? draws.templatesFolder()) else { return }
        draws.underlay = true
        draws.useUnderlay(url)
    }

    private func findUnderlay() {
        guard let url = FilePick.file([.image, .pdf], from: draws.projectFolder ?? draws.templatesFolder()) else { return }
        draws.underlay = true
        draws.findUnderlay(url)
    }

    private var addEntries: [MenuEntry] {
        var entries: [MenuEntry] = [.head(id: "board.pages", label: appearance.text("draws.board.add.page"))]
        entries += draws.boardSetup.pageMasters.map { master in
            .row(MenuItem(id: "master." + master.id, label: Text(verbatim: master.name)) { draws.addPage(master: master.id) })
        }
        entries.append(.separator(id: "board.pictures"))
        entries.append(.row(MenuItem(id: "board.file", label: appearance.text("draws.board.add.file")) { BoardPictures.choose(draws) }))
        entries.append(.row(MenuItem(id: "board.stash", label: appearance.text("draws.board.stash")) { stashing = true }))
        return entries
    }
}
