import Chrome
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

    private var shelved: Bool { draws.editor == .configurator || draws.editor == .plan || draws.editor == .draw }

    var body: some View {
        let name = appearance.string(draws.editor.key)
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, search: shelved ? search : nil, fold: LaneFold(desk: desk, lane: .leading, name: name)) {
                HeaderTitle(text: Text(verbatim: name), help: appearance.text(draws.editor.subtitleKey))
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    SourceBlock(draws: draws)
                        .padding(.top, Raster.contentTop)
                    VStack(alignment: .leading, spacing: 0) {
                        if draws.editor == .draw {
                            SymbolLibrary(draws: draws, query: searching ? query : "")
                        } else if shelved {
                            CabinetLibrary(draws: draws, drag: drag, query: searching ? query : "")
                        } else if draws.editor == .board {
                            BoardPages(draws: draws)
                        } else if draws.editor == .files {
                            FilesShelves(draws: draws)
                        } else if draws.editor == .compare {
                            CompareStates(draws: draws)
                        }
                    }
                    .padding(.horizontal, Raster.listInset)
                    .padding(.vertical, Raster.contentTop)
                }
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
        let symbols = draws.editor == .draw
        return HeadSearch(query: $query, active: searching, placeholder: appearance.text(symbols ? "draws.symbols.search.prompt" : "draws.library.search.prompt"),
                          labelKey: symbols ? "draws.symbols.search" : "draws.library.search",
                   toggle: {
                       searching.toggle()
                       if !searching { query = "" }
                   },
                   submit: {})
    }
}
