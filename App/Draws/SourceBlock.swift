import AppKit
import Chrome
import Core
import Design
import Draws
import Project
import Shell
import SwiftUI

/// Left lane, first: where the work belongs, which variant is open, and what comes onto it.
struct SourceBlock: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var projectAnchor = AnchorBox()
    @State private var variantAnchor = AnchorBox()
    @State private var addAnchor = AnchorBox()
    @State private var underlayAnchor = AnchorBox()
    @State private var stashing = false

    private static let addition = "variant.add"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if draws.linksProjects() {
                FieldRow(label: appearance.text("draws.project")) {
                    ChoiceButton(label: Text(verbatim: draws.project?.title ?? appearance.string("draws.project.without")), truncation: .middle,
                                 entries: projectEntries, anchor: projectAnchor)
                }
            }
            if draws.editor != .files {
                FieldRow(label: appearance.text("draws.variants")) {
                    variants
                }
            }
            switch draws.editor {
            case .draw:
                FieldRow(label: appearance.text("draws.sketch.underlay")) {
                    ChoiceButton(label: underlayName, truncation: .middle, entries: { underlayEntries }, anchor: underlayAnchor)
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

    private var variants: some View {
        let options = draws.variants.map { SegmentOption(id: $0.id, label: Text(verbatim: $0.letter)) }
            + [SegmentOption(id: Self.addition, label: Text(verbatim: "+"))]
        return SegmentedControl(options: options, selection: Binding(get: { draws.currentID ?? "" }, set: { id in
            if id == Self.addition {
                variantAnchor.showMenu(variantEntries)
            } else {
                draws.select(id)
            }
        }))
        .fixedSize()
        .background(AnchorMarker(box: variantAnchor))
        .accessibilityLabel(appearance.text("draws.variants"))
    }

    private var variantEntries: [MenuEntry] {
        var entries: [MenuEntry] = [.row(MenuItem(id: "variant.new", label: appearance.text("draws.variant.new")) { draws.add() })]
        if let current = draws.current {
            entries.append(.row(MenuItem(id: "variant.clone", label: Text(verbatim: appearance.format("draws.variant.clone", current.letter))) {
                draws.clone(current.id)
            }))
        }
        return entries
    }

    private func projectEntries() -> [MenuEntry] {
        var entries: [MenuEntry] = [
            .row(MenuItem(id: "none", label: appearance.text("draws.project.without"), checked: draws.projectID == nil) {
                draws.choose(project: nil)
            }),
        ]
        let recent = draws.recentProjects
        if !recent.isEmpty { entries.append(.separator(id: "recent")) }
        entries += recent.map { project in
            .row(MenuItem(id: project.id, label: Text(verbatim: project.title), meta: project.number.isEmpty ? nil : Text(verbatim: project.number),
                          checked: draws.projectID == project.id) {
                draws.choose(project: project.id)
            })
        }
        entries.append(.separator(id: "find"))
        entries.append(.row(MenuItem(id: "search", label: appearance.text("draws.project.search")) { draws.searchingProjects = true }))
        entries.append(.row(MenuItem(id: "folder", label: appearance.text("draws.project.folder")) { chooseFolder() }))
        return entries
    }

    private func chooseFolder() {
        guard let url = FilePick.folder(prompt: appearance.string("draws.project.choose")) else { return }
        draws.unknownFolder = !draws.choose(folder: url)
        if draws.unknownFolder { draws.searchingProjects = true }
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
