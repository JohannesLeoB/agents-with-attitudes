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
    @State private var adding = AnchorBox()

    var body: some View {
        SectionHead(text: appearance.text("draws.board.pages"))
        LaneRow(glyph: .doc, label: appearance.text("draws.board.cover"), selected: draws.boardPage == nil) {
            draws.boardPage = nil
            draws.selection = nil
        }
        ForEach(draws.board.pages) { page in
            LaneRow(glyph: page.isCollage ? .board : .grid,
                    label: Text(verbatim: Format.join([String(draws.pageNumber(page.id)), Format.join([page.heading, page.topic], separator: "/")])),
                    selected: draws.boardPage == page.id) {
                draws.boardPage = page.id
                draws.selection = nil
            }
        }
        TextButton(label: appearance.text("draws.board.add.page"), size: .compact) {
            adding.showMenu(draws.setup.board.pageMasters.map { master in
                .row(MenuItem(id: "master." + master.id, label: Text(verbatim: master.name)) { draws.addPage(master: master.id) })
            })
        }
        .background(AnchorMarker(box: adding))
        .padding(.vertical, CGFloat(Tokens.Spacing.step8))
        if let page = draws.shownPage {
            HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                SymbolButton(help: appearance.string("draws.board.page.up"), glyph: .up) { draws.movePage(page.id, by: -1) }
                SymbolButton(help: appearance.string("draws.board.page.down"), glyph: .down) { draws.movePage(page.id, by: 1) }
                SymbolButton(help: appearance.string("draws.board.page.remove"), glyph: .trash) { draws.removePage(page.id) }
            }
        }
        TextButton(label: appearance.text("draws.board.add.file"), size: .compact) { choosePictures() }
            .padding(.top, CGFloat(Tokens.Spacing.step8))
    }

    private func choosePictures() {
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
        var words = url.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: "_", with: " ").replacingOccurrences(of: "-", with: " ")
            .split(separator: " ").map(String.init)
        while let last = words.last, last.count >= 4, last.allSatisfy(\.isNumber) { words.removeLast() }
        let folder = url.deletingLastPathComponent().lastPathComponent
        return [folder, words.joined(separator: " ")]
    }
}
