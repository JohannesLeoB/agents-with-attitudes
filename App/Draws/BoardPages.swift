import AppKit
import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

/// Left lane of the moodboard: title page, content pages, adding pages and pictures.
struct BoardPages: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        SectionHead(text: appearance.text("draws.board.pages"))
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
        SectionHead(text: appearance.text("draws.board.masters"))
        ForEach(draws.boardSetup.masters) { master in
            LaneRow(glyph: .docText, label: Text(verbatim: master.name), selected: draws.editingMaster == master.id) {
                draws.editingMaster = master.id
                draws.selection = nil
            }
        }
        .onAppear { draws.loadMasters() }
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
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image]
        panel.directoryURL = draws.projectFolder ?? draws.templatesFolder()
        guard panel.runModal() == .OK else { return }
        draws.addPictures(panel.urls, lines: BoardCaption.lines)
    }
}

/// First caption guess from a file name: words without separators and trailing numbers.
enum BoardCaption {
    static func lines(_ url: URL) -> [String] {
        [url.deletingLastPathComponent().lastPathComponent, title(url.lastPathComponent)]
    }

    static func title(_ name: String) -> String {
        var words = (name as NSString).deletingPathExtension
            .replacingOccurrences(of: "_", with: " ").replacingOccurrences(of: "-", with: " ")
            .split(separator: " ").map(String.init)
        while let last = words.last, last.count >= 4, last.allSatisfy(\.isNumber) { words.removeLast() }
        return words.joined(separator: " ")
    }
}
