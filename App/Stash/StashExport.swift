import AppKit
import Chrome
import Core
import Stash
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct StashExport {
    let app: AppState
    let appearance: Appearance

    func entries(view: [Item], title: String, all: [Item]) -> [MenuEntry] {
        [
            .head(id: "export.head", label: appearance.text("stash.export.head")),
            .row(MenuItem(id: "export.csv.view", label: appearance.text("stash.export.csvView")) { csv(view, name: title) }),
            .row(MenuItem(id: "export.csv.all", label: appearance.text("stash.export.csvAll")) { csv(all, name: app.datasetName) }),
            .row(MenuItem(id: "export.json", label: appearance.text("stash.export.json")) { json() }),
            .row(MenuItem(id: "export.pdf.view", label: appearance.text("stash.export.pdfView")) { pdf(view, title: title) }),
        ]
    }

    func entries(picked: [Item]) -> [MenuEntry] {
        let title = appearance.format("stash.picked.count", Format.number(picked.count))
        return [
            .row(MenuItem(id: "export.csv.picked", label: appearance.text("stash.export.csvPicked")) { csv(picked, name: title) }),
            .row(MenuItem(id: "export.pdf.picked", label: appearance.text("stash.export.pdfPicked")) { pdf(picked, title: title) }),
        ]
    }

    func csv(_ items: [Item], name: String) {
        app.trace("export.csv")
        save(ItemExportEngine.csv(items), name: name, type: .commaSeparatedText)
    }

    func json() {
        app.trace("export.json")
        guard let file = app.shelf?.file(of: app.datasetID) else { return }
        do { save(try file.encoded(), name: app.datasetName, type: .json) } catch { app.fail(error, title: appearance.string("stash.export.failed")) }
    }

    func pdf(_ items: [Item], title: String) {
        app.trace("export.pdf")
        let rows = items.map { item in
            SheetLine(name: item.title(appearance), maker: item.manufacturer, stock: item.countText(appearance)) {
                item.picture?.cgImage(forProposedRect: nil, context: nil, hints: nil)
            }
        }
        let columns = ["stash.export.column.name", "stash.export.column.maker", "stash.export.column.stock"].map(appearance.string)
        let data = ItemExportEngine.sheet(rows, title: StashText.join([app.datasetName, title]), columns: columns) { page, pages in
            appearance.format("stash.export.page", Format.number(page), Format.number(pages))
        }
        save(data, name: title, type: .pdf)
    }

    func receipt(_ text: String, name: String) {
        app.trace("receipt.pdf")
        save(ItemExportEngine.receipt(text), name: name, type: .pdf)
    }

    private func save(_ data: Data?, name: String, type: UTType) {
        guard let data else { return app.fail(CocoaError(.fileWriteUnknown), title: appearance.string("stash.export.failed")) }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [type]
        panel.nameFieldStringValue = name
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data.write(to: url, options: .atomic)
            app.notify(appearance.format("stash.export.saved", url.lastPathComponent))
        } catch { app.fail(error, title: appearance.string("stash.export.failed")) }
    }
}
