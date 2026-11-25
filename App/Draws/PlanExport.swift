import AppKit
import Chrome
import Draws
import SwiftUI

@MainActor
enum PlanExport {
    static let folder = "alfa_draws"

    /// Files the plan into the project when the work has one, else asks where to save it.
    static func file(_ draws: DrawsState) {
        guard !draws.filing else { return }
        guard let variant = draws.current else { return draws.fail(.plan(PlanGap.noZone.key)) }
        if let gap = draws.planGap { return draws.fail(.plan(gap.key)) }
        guard let url = render(draws) else { return draws.fail(.plan(unrendered)) }
        if draws.canFile { return draws.startFiling(url, of: variant) }
        guard let target = SaveFlow.target(name: url.lastPathComponent, types: [.pdf]) else { return }
        try? FileManager.default.removeItem(at: target)
        guard (try? FileManager.default.moveItem(at: url, to: target)) != nil else { return draws.fail(.plan(unrendered)) }
        NSWorkspace.shared.activateFileViewerSelecting([target])
    }

    static let unrendered = "draws.failure.unrendered"

    static func render(_ draws: DrawsState, date: Date = Date()) -> URL? {
        guard let variant = draws.current, draws.planReady else { return nil }
        let scale = draws.planScale
        let appearance = Appearance(dark: false, still: true)
        let unit = PlanEngine.pointsPerMillimetre
        let sheet = draws.setup.sheet
        let facts = DrawsText.facts(draws, variant, scale: scale, date: date, appearance)
        let name = PlanEngine.fileName(draws.setup.fileName, facts: facts, date: date)
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(folder, isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        guard (try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)) != nil else { return nil }
        let url = base.appendingPathComponent(name)
        let content = PlanSheet(draws: draws, variant: variant, unit: unit, date: date, printed: true)
            .environment(\.appearance, appearance)
        let renderer = ImageRenderer(content: content)
        var box = CGRect(x: 0, y: 0, width: sheet.width * unit, height: sheet.height * unit)
        var written = false
        renderer.render { _, draw in
            guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
            context.closePDF()
            written = true
        }
        return written ? url : nil
    }
}
