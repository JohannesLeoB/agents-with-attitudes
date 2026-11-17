import Foundation
import SwiftData

@MainActor
public enum ItemStore {
    public static func add(items: [Item], filter: SidebarFilter, context: ModelContext, app: AppState) {
        app.trace("item.add")
        let item = Item(position: (items.map(\.position).max() ?? 0) + 1)
        item.name = "Neuer Artikel"
        item.status = .draft
        switch filter {
        case .container(let name): item.container = name
        case .category(let name): item.mainCategory = name
        case .subcategory(let main, let sub):
            item.mainCategory = main
            item.subcategory = sub
        default: break
        }
        if app.datasetID == Dataset.first.id {
            if item.container.isEmpty { item.container = items.last?.container ?? "Container 1" }
        } else {
            if case .category = filter {} else if case .subcategory = filter {} else { item.mainCategory = "" }
            if item.container.isEmpty { item.container = items.last?.container ?? "" }
        }
        context.insert(item)
        context.saveLogged()
        app.search = ""
        app.workspace = .items(filter)
        app.select(item.position)
        app.detailTab = .master
        app.isEditing = true
    }

    public static func addScanned(code: String, items: [Item], context: ModelContext, app: AppState) {
        app.trace("item.add", code: "scan")
        let item = Item(position: (items.map(\.position).max() ?? 0) + 1)
        item.name = "Neuer Artikel"
        item.status = .draft
        item.container = items.last?.container ?? "Container 1"
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        switch ScanResolver.field(for: trimmed) {
        case .ean: item.ean = trimmed
        case .manufacturerNumber: item.manufacturerNumber = trimmed
        }
        context.insert(item)
        context.saveLogged()
        app.search = ""
        app.workspace = .items(.all)
        app.select(item.position)
        app.detailTab = .master
        app.isEditing = true
    }

    public static func addRecognized(_ guess: RecognizedItem, code: String?, image: URL?, items: [Item], context: ModelContext, app: AppState) {
        app.trace("item.add", code: "photo")
        let item = Item(position: (items.map(\.position).max() ?? 0) + 1)
        item.name = "Neuer Artikel"
        item.status = .draft
        item.container = items.last?.container ?? "Container 1"
        item.apply(guess, code: code)
        if let image {
            let name = ImageStore.photoName(position: item.position, pathExtension: image.pathExtension)
            if let stored = try? ImageStore.importImage(from: image, preferredName: name) { item.imageFile = stored }
        }
        context.insert(item)
        context.saveLogged()
        app.search = ""
        app.workspace = .items(.all)
        app.select(item.position)
        app.detailTab = .master
        app.isEditing = true
    }

    public static func delete(_ item: Item, context: ModelContext, app: AppState) {
        app.trace("item.delete")
        guard item.status.allowsDelete else {
            app.fail(StashError.blocked("Pos \(item.position) ist \(item.status.title.lowercased()). Gelöscht wird aus Entwurf oder Archiv. Setze den Artikel dazu auf „Archiviert“."),
                     title: "Löschen nicht erlaubt")
            return
        }
        let position = item.position
        func purge<T: PersistentModel>(_ type: T.Type, _ predicate: Predicate<T>) {
            let found = (try? context.fetch(FetchDescriptor<T>(predicate: predicate))) ?? []
            for entry in found { context.delete(entry) }
        }
        purge(Relation.self, #Predicate<Relation> { $0.positionA == position || $0.positionB == position })
        purge(BomLine.self, #Predicate<BomLine> { $0.parentPosition == position || $0.childPosition == position })
        purge(BasketLine.self, #Predicate<BasketLine> { $0.position == position })
        purge(StockEntry.self, #Predicate<StockEntry> { $0.itemPosition == position })
        let attachments = (try? context.fetch(FetchDescriptor<Attachment>(predicate: #Predicate<Attachment> { $0.itemPosition == position }))) ?? []
        for attachment in attachments {
            AttachmentStore.remove(attachment.filename)
            context.delete(attachment)
        }
        app.close(position)
        context.delete(item)
        context.saveLogged()
    }

    public static func setStatus(_ item: Item, to status: ItemStatus, context: ModelContext, app: AppState) {
        app.trace("item.status", code: status.rawValue)
        guard accepts(item, status) else {
            app.fail(StashError.invalid("Ein aktiver Artikel braucht eine Bezeichnung."), title: "Status nicht geändert")
            return
        }
        item.status = status
        context.saveLogged()
        app.notify("Pos \(item.position): \(status.title)")
    }

    public static func accepts(_ item: Item, _ status: ItemStatus) -> Bool {
        status != .active || !item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public static func lookup(_ code: String, in items: [Item]) -> Item? {
        let text = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let lower = text.lowercased()
        if let position = Int(text), let hit = items.first(where: { $0.position == position }), items.filter({ $0.ean == text }).isEmpty { return hit }
        return items.first { $0.ean == text }
            ?? items.first { $0.sku.lowercased() == lower }
            ?? items.first { !$0.manufacturerNumber.isEmpty && $0.manufacturerNumber.lowercased() == lower }
    }
}
