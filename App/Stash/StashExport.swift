import AppKit
import Chrome
import Core
import Shell
import Stash
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct StashExport {
    let app: StashState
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
        let title = appearance.format("chrome.selection.count", Format.number(picked.count))
        return [
            .row(MenuItem(id: "export.csv.picked", label: appearance.text("stash.export.csvPicked")) { csv(picked, name: title) }),
            .row(MenuItem(id: "export.pdf.picked", label: appearance.text("stash.export.pdfPicked")) { pdf(picked, title: title) }),
        ]
    }

    func checkout(_ items: [Item], quantities: [Int: Int] = [:], targets: [CheckoutTarget], first: [MenuEntry] = []) -> [MenuEntry] {
        var menu: [MenuEntry] = [.head(id: "checkout.head", label: appearance.text("stash.picked.checkout"))] + first
        let pieces = items.map { piece($0, quantity: quantities[$0.position]) }
        menu += targets.map { target in
            let fitting = pieces.count { target.refusal(of: $0) == nil }
            let meta = fitting == pieces.count ? nil
                : Text(verbatim: appearance.format("stash.checkout.fits", Format.number(fitting), Format.number(pieces.count)))
            return .row(MenuItem(id: "checkout." + target.id, label: Text(verbatim: target.label()), meta: meta) {
                send(items, quantities: quantities, to: target)
            })
        }
        menu.append(.separator(id: "checkout.separator"))
        return menu + entries(picked: items)
    }

    func send(_ items: [Item], quantities: [Int: Int] = [:], to target: CheckoutTarget) {
        app.trace("checkout")
        let pieces = items.map { piece($0, quantity: quantities[$0.position]) }
        let app = app
        Task { @MainActor in
            let (result, refused) = await target.take(pieces)
            if let failure = result.failure { return app.fail(failure, title: Phrase("stash.checkout.failed")) }
            var parts: [Phrase] = []
            if result.taken > 0 { parts.append(Phrase("stash.picked.checkoutDone", count: result.taken, target.label())) }
            parts += CheckoutNeed.allCases.compactMap { need in
                refused[need].map { Phrase("stash.checkout.refused." + need.rawValue, count: $0) }
            }
            guard !parts.isEmpty else { return }
            app.notify(.joined(parts, separator: " · "), undo: result.undo, failed: result.taken == 0)
        }
    }

    private func piece(_ item: Item, quantity: Int?) -> CheckoutPiece {
        CheckoutPiece(picture: item.pictureURL(app.images), roles: ItemRoleEngine.values(of: item), origin: app.datasetName,
                      reference: app.datasetID + ":" + String(item.position), quantity: quantity)
    }

    func csv(_ items: [Item], name: String) {
        app.trace("export.csv")
        save(ItemExportEngine.csv(items), name: name, type: .commaSeparatedText)
    }

    func json() {
        app.trace("export.json")
        guard let file = app.shelf?.file(of: app.datasetID) else { return }
        do { save(try file.encoded(), name: app.datasetName, type: .json) } catch { app.fail(error, title: Phrase("stash.export.failed")) }
    }

    func pdf(_ items: [Item], title: String) {
        app.trace("export.pdf")
        let rows = items.map { item in
            SheetLine(name: item.title(appearance), maker: item.manufacturer, stock: item.countText(appearance)) {
                item.picture(app.images)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
            }
        }
        let columns = ["stash.export.column.name", "stash.export.column.maker", "stash.export.column.stock"].map(appearance.string)
        let data = ItemExportEngine.sheet(rows, title: Format.join([app.datasetName, title]), columns: columns) { page, pages in
            appearance.format("stash.export.page", Format.number(page), Format.number(pages))
        }
        save(data, name: title, type: .pdf)
    }

    func checkout(_ text: String, name: String) {
        app.trace("receipt.pdf")
        save(ItemExportEngine.textPages(text), name: name, type: .pdf)
    }

    private func save(_ data: Data?, name: String, type: UTType) {
        guard let data else { return app.fail(StashError("stash.export.unrendered"), title: Phrase("stash.save.failed")) }
        app.report(SaveFlow.run(name: name, types: [type]) { try data.write(to: $0, options: .atomic) })
    }
}
