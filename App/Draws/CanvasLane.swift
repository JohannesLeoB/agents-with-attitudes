import AppKit
import Chrome
import Core
import Design
import Draws
import Project
import Shell
import SwiftUI

struct CanvasLane: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.undoManager) private var undoManager
    let draws: DrawsState
    let desk: DeskState
    let drag: DrawsDrag
    let surfaces: DrawsSurfaces
    @State private var scrolled = false
    @State private var pictures = BoardImages()

    var body: some View {
        VStack(spacing: 0) {
            head
            if draws.searchingProjects {
                found
            } else {
                canvas
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: draws.linksProjects()) { _, linked in
            if !linked { draws.choose(project: nil) }
        }
        .onChange(of: undoManager.map(ObjectIdentifier.init), initial: true) { draws.undoManager = undoManager }
        .eventMonitor(.keyDown, active: drag.phase == .floating) { sample in
            guard sample.event.charactersIgnoringModifiers == "\u{1b}" else { return false }
            drag.cancel()
            return true
        }
    }

    private var canvas: some View {
        VStack(spacing: 0) {
            Group {
                if draws.editor == .draw {
                    SketchCanvas(draws: draws, desk: surfaces.sketch)
                } else if draws.editor == .files {
                    DrawsFiles(draws: draws)
                } else if draws.editor == .board {
                    BoardCanvas(draws: draws, images: pictures, company: draws.company(), desk: surfaces.board)
                } else if draws.editor == .plan {
                    PlanCanvas(draws: draws, drag: drag, surfaces: surfaces)
                } else if draws.editor == .compare {
                    CompareCanvas(draws: draws, surfaces: surfaces)
                } else {
                    DotCanvas {
                        switch draws.editor {
                        case .configurator: ConfiguratorCanvas(draws: draws, drag: drag)
                        case .draw, .board, .plan, .compare, .render, .files:
                            ContentPlaceholder(kind: .empty,
                                               text: Text(verbatim: appearance.format("draws.canvas.empty", appearance.string(draws.editor.key))))
                        }
                    }
                }
            }
            .padding(Raster.listInset)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { drag.canvas = $0 }
            foot
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var head: some View {
        LaneHead(scrolled: scrolled, fold: LaneFold(desk: desk, lane: .center, name: draws.project?.title ?? appearance.string(draws.editor.key))) {
            HeaderTitle(text: appearance.text(draws.editor.key), detail: appearance.text(draws.editor.subtitleKey))
        }
    }

    /// Where the piece belongs and how far it is: project, state and editor, the stage on the right.
    private var foot: some View {
        let place = draws.project?.title ?? (draws.draftName.isEmpty ? appearance.string("draws.project.without") : draws.draftName)
        let state = draws.current.map { DrawsText.variant($0.letter, appearance) }
        return HStack(spacing: Raster.gap) {
            Text(verbatim: [place, state, appearance.string(draws.editor.key)].compactMap { $0 }.joined(separator: " › "))
                .designText(\.inkTertiary, Tokens.TextStyle.caption)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
            if draws.editor.live, draws.current != nil {
                StageChip(label: appearance.text(draws.stage.key))
            }
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
        .padding(.bottom, CGFloat(Tokens.Spacing.step8))
    }

    private var projectSearch: HeadSearch {
        @Bindable var draws = draws
        return HeadSearch(query: $draws.projectQuery, active: draws.searchingProjects, placeholder: appearance.text("draws.project.search.prompt"),
                          labelKey: "draws.project.search",
                          toggle: {
                              draws.unknownFolder = false
                              draws.searchingProjects.toggle()
                          },
                          submit: {
                              guard let first = draws.foundProjects.first else { return }
                              draws.searchingProjects = false
                              draws.addCurrent(toProject: first.id)
                          })
    }

    private var found: some View {
        let projects = draws.foundProjects
        return ScrollView {
            VStack(spacing: 0) {
                LaneSearch(search: projectSearch)
                    .padding(.bottom, Raster.listInset)
                ForEach(projects) { project in
                    LaneRow(glyph: .folder, label: Text(verbatim: project.title), selected: draws.projectID == project.id,
                            count: project.number.isEmpty ? nil : project.number) {
                        draws.searchingProjects = false
                        draws.addCurrent(toProject: project.id)
                    }
                }
                LaneRow(glyph: .folder, label: appearance.text("draws.project.folder"), selected: false) { chooseFolder() }
                if projects.isEmpty || draws.unknownFolder {
                    Text(verbatim: appearance.string(draws.unknownFolder ? "draws.project.folder.unknown" : "draws.project.search.none"))
                        .designText(\.inkTertiary, Tokens.TextStyle.caption)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Raster.listInset)
                }
            }
            .padding(Raster.listInset)
        }
        .scrollIndicators(.never)
        .scrollEdge($scrolled)
    }

    private func chooseFolder() {
        guard let url = FilePick.folder(prompt: appearance.string("draws.project.choose")) else { return }
        draws.unknownFolder = !draws.choose(folder: url)
        if draws.unknownFolder { draws.searchingProjects = true }
    }
}
