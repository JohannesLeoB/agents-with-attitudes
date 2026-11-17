import Chrome
import Core
import Design
import Draws
import Project
import Shell
import SwiftUI

struct EditorLane: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let folders: FolderConnectorState
    let desk: DeskState
    @State private var scrolled = false

    var body: some View {
        let name = appearance.string(draws.editor.key)
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, lane: .leading, fold: LaneFold(desk: desk, lane: .leading, name: name)) {
                HeaderTitle(text: Text(verbatim: name), help: appearance.text(draws.editor.subtitleKey))
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch draws.editor {
                    case .configurator:
                        ZoneList(draws: draws)
                        SegmentList(draws: draws)
                        MaterialList(draws: draws)
                        RoomChoice(draws: draws)
                    case .plan:
                        SheetList(draws: draws)
                    case .draw, .board, .render:
                        EmptyView()
                    }
                    LayerList(draws: draws, headed: draws.editor.live)
                }
                .padding(.horizontal, Raster.listInset)
                .padding(.vertical, Raster.contentTop)
            }
            .scrollIndicators(.hidden)
            .scrollEdge($scrolled)
            EditorDeck(draws: draws)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { folders.reconnect() }
        .task(id: folders.connected) { await draws.projects.reload() }
    }
}

struct LayerList: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let headed: Bool

    var body: some View {
        if headed {
            SectionHead(text: appearance.text("draws.layers"))
        }
        ForEach(draws.editor.layers) { layer in
            let visible = !draws.isHidden(layer)
            let name = appearance.string(layer.key)
            LaneRow(glyph: visible ? .eye : .eyeOff, ink: DrawsIcon.tone(layer.tone, appearance), label: Text(verbatim: name), selected: false) {
                draws.toggle(layer)
            }
            .opacity(visible ? 1 : Tokens.Opacity.layerHidden)
            .help(Text(verbatim: appearance.format(visible ? "draws.layer.hide" : "draws.layer.show", name)))
            .animation(appearance.ease(Tokens.Duration.toggle), value: visible)
        }
    }
}

struct SheetList: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        let sheet = draws.setup.sheet
        if sheet.drawable {
            LaneRow(glyph: .plan, label: Text(verbatim: sheet.name.isEmpty ? sheet.format : sheet.name), selected: true,
                    count: draws.planScale.map { PlanEngine.scaleLabel($0) }, countTone: \.onInverseSecondary) {}
        }
    }
}
