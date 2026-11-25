import AppKit
import Chrome
import Core
import Draws
import Shell
import SwiftUI

struct BoardPages: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        LaneRow(glyph: .doc, label: appearance.text("draws.board.cover"), selected: draws.editingMaster == nil && draws.boardPage == nil) {
            draws.editingMaster = nil
            draws.boardPage = nil
            draws.selection = nil
        }
        ForEach(draws.board.pages) { page in
            LaneRow(glyph: page.isCollage ? .board : .grid,
                    label: Text(verbatim: Format.join([String(draws.pageNumber(page.id)), Format.join([page.heading, page.topic], separator: "/")])),
                    selected: draws.editingMaster == nil && draws.boardPage == page.id, menu: { entries(page) }) {
                draws.editingMaster = nil
                draws.boardPage = page.id
                draws.selection = nil
            }
        }
        if !draws.board.collection.isEmpty {
            SectionHead(text: appearance.text("draws.board.collection"))
            ForEach(draws.board.collection) { picked in
                collected(picked)
            }
        }
        SectionHead(text: appearance.text("draws.board.masters"))
        ForEach(draws.boardSetup.masters) { master in
            LaneRow(glyph: .docText, label: Text(verbatim: master.name), selected: draws.editingMaster == master.id) {
                draws.editingMaster = master.id
                draws.selection = nil
            }
        }
        .onAppear { draws.loadMasters() }
    }

    @ViewBuilder
    private func collected(_ picked: BoardCollected) -> some View {
        let name = picked.lines.first { !$0.isEmpty } ?? URL(fileURLWithPath: picked.path).lastPathComponent
        let row = LaneRow(glyph: .attach, label: Text(verbatim: name), selected: false, menu: {
            [.row(MenuItem(id: "collection.place", label: appearance.text("draws.board.collection.place")) { draws.placeCollected(picked.id) }),
             .row(MenuItem(id: "collection.remove", label: appearance.text("draws.board.collection.remove")) { draws.removeCollected(picked.id) })]
        }) { draws.placeCollected(picked.id) }
        if let url = draws.collectedURL(picked) {
            row.draggable(url)
        } else {
            row
        }
    }

    private func entries(_ page: BoardPage) -> [MenuEntry] {
        [.row(MenuItem(id: "page.up", label: appearance.text("draws.board.page.up")) { draws.movePage(page.id, by: -1) }),
         .row(MenuItem(id: "page.down", label: appearance.text("draws.board.page.down")) { draws.movePage(page.id, by: 1) }),
         .separator(id: "page.line"),
         .row(MenuItem(id: "page.remove", label: appearance.text("draws.board.page.remove")) { draws.removePage(page.id) })]
    }
}

enum BoardPictures {
    @MainActor
    static func choose(_ draws: DrawsState) {
        let urls = FilePick.files([.image], multiple: true, from: draws.projectFolder ?? draws.templatesFolder())
        guard urls.isEmpty == false else { return }
        draws.addPictures(urls)
    }
}
