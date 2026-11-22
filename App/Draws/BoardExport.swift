import AppKit
import Chrome
import Core
import Draws
import SwiftUI

/// Prints the moodboard, title page first, as one PDF: into the project's presentation folder, else where the user saves it.
@MainActor
enum BoardExport {
    /// Writes the moodboard PDF; true when it landed in the project or where the save panel pointed.
    @discardableResult
    static func file(_ draws: DrawsState, company: String, date: Date = Date()) async -> Bool {
        guard !draws.filing, let variant = draws.current else { return false }
        let images = BoardImages()
        await images.preload(draws.board.pages.flatMap { $0.pieces.map(\.path) }, from: draws)
        guard let url = render(draws, images: images, company: company, date: date) else {
            draws.fail(.plan(PlanExport.unrendered))
            return false
        }
        if draws.canFile {
            draws.startFiling(url, of: variant)
            return true
        }
        let panel = NSSavePanel()
        panel.appearance = ForeignContent.panel
        panel.nameFieldStringValue = url.lastPathComponent
        panel.allowedContentTypes = [.pdf]
        guard panel.runModal() == .OK, let target = panel.url else { return false }
        try? FileManager.default.removeItem(at: target)
        guard (try? FileManager.default.moveItem(at: url, to: target)) != nil else {
            draws.fail(.plan(PlanExport.unrendered))
            return false
        }
        NSWorkspace.shared.activateFileViewerSelecting([target])
        return true
    }

    /// The PDF as it would be printed, for the preview; nothing is filed.
    static func preview(_ draws: DrawsState, company: String, date: Date = Date()) async -> URL? {
        let images = BoardImages()
        await images.preload(draws.board.pages.flatMap { $0.pieces.map(\.path) }, from: draws)
        return render(draws, images: images, company: company, date: date)
    }

    static func render(_ draws: DrawsState, images: BoardImages, company: String, date: Date) -> URL? {
        let setup = draws.boardSetup
        let board = draws.board
        let facts = ["firma": company, "raum": board.room, "kunde": board.client, "projekt": draws.project?.title ?? ""]
        let name = PlanEngine.fileName(setup.fileName.isEmpty ? "<JJMMTT>_Moodboard.pdf" : setup.fileName, facts: facts, date: date)
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(PlanExport.folder, isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        guard (try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)) != nil else { return nil }
        let url = base.appendingPathComponent(name)
        var box = CGRect(x: 0, y: 0, width: setup.width, height: setup.height)
        guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return nil }
        let appearance = Appearance(dark: false, still: true)
        for page in [nil] + board.pages.map(Optional.some) {
            let sheet = BoardSheet(draws: draws, images: images, page: page, selected: nil, company: company, printed: true)
                .environment(\.appearance, appearance)
            ImageRenderer(content: sheet).render { _, draw in
                context.beginPDFPage(nil)
                draw(context)
                context.endPDFPage()
            }
        }
        context.closePDF()
        return url
    }
}
