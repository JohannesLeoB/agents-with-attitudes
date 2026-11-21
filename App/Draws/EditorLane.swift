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
    let drag: DrawsDrag
    @State private var scrolled = false
    @State private var searching = false
    @State private var query = ""

    private var shelved: Bool { draws.editor == .configurator || draws.editor == .plan }

    var body: some View {
        let name = appearance.string(draws.editor.key)
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, search: shelved ? search : nil, fold: LaneFold(desk: desk, lane: .leading, name: name)) {
                HeaderTitle(text: Text(verbatim: name), help: appearance.text(draws.editor.subtitleKey))
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if shelved {
                        CabinetLibrary(draws: draws, drag: drag, query: searching ? query : "")
                    } else if draws.editor == .board {
                        BoardPages(draws: draws)
                    } else if draws.editor == .files {
                        FilesShelves(draws: draws)
                    } else {
                        LayerList(draws: draws, headed: draws.editor.live)
                    }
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
        .task { await draws.projects.loadIfNeeded() }
    }
}

extension EditorLane {
    private var search: HeadSearch {
        HeadSearch(query: $query, active: searching, placeholder: appearance.text("draws.library.search.prompt"), labelKey: "draws.library.search",
                   toggle: {
                       searching.toggle()
                       if !searching { query = "" }
                   },
                   submit: {})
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
            .opacity(visible ? 1 : Tokens.Opacity.faint)
            .help(Text(verbatim: appearance.format(visible ? "draws.layer.hide" : "draws.layer.show", name)))
            .animation(appearance.ease(Tokens.Duration.toggle), value: visible)
        }
    }
}
