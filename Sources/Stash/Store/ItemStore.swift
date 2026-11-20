import Foundation
import SwiftData

@MainActor
public enum ItemStore {
    public static func fresh(after items: [Item], status: ItemStatus) -> Item {
        let item = Item(position: (items.map(\.position).max() ?? 0) + 1)
        item.status = status
        item.container = items.last?.container ?? ""
        return item
    }

    public static func add(items: [Item], filter: SidebarFilter, name: String, context: ModelContext, app: StashState) {
        app.trace("item.add")
        let item = fresh(after: items, status: .draft)
        item.name = name
        if app.datasetID != Dataset.first.id { item.mainCategory = "" }
        switch filter {
        case .container(let name): item.container = name
        case .category(let name): item.mainCategory = name
        case .subcategory(let main, let sub):
            item.mainCategory = main
            item.subcategory = sub
        default: break
        }
        open(item, filter: filter, context: context, app: app)
    }

    public static func addScanned(code: String, items: [Item], name: String, context: ModelContext, app: StashState) {
        app.trace("item.add", code: "scan")
        let item = fresh(after: items, status: .draft)
        item.name = name
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        switch ScanResolver.field(for: trimmed) {
        case .ean: item.ean = trimmed
        case .manufacturerNumber: item.manufacturerNumber = trimmed
        }
        open(item, filter: .all, context: context, app: app)
    }

    private static func open(_ item: Item, filter: SidebarFilter, context: ModelContext, app: StashState) {
        context.insert(item)
        context.saveLogged()
        app.search = ""
        app.workspace = .items(filter)
        app.select(item.position)
        app.detailTab = .master
        app.isEditing = true
    }

    public static func delete(_ item: Item, context: ModelContext, app: StashState) {
        app.trace("item.delete")
        guard item.status.allowsDelete else {
            app.fail(StashError("stash.error.deleteBlocked." + item.status.rawValue, String(item.position)), title: Phrase("stash.item.deleteRefused"))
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
        let files = attachments.map(\.filename)
        for attachment in attachments { context.delete(attachment) }
        app.close(position)
        context.delete(item)
        guard context.saveLogged() else { return }
        for file in files {
            do { try app.attachments.remove(file) } catch { app.fail(error, title: Phrase("stash.media.attach.unremoved")) }
        }
    }

    public static func setStatus(_ item: Item, to status: ItemStatus, context: ModelContext, app: StashState) {
        app.trace("item.status", code: status.rawValue)
        guard accepts(item, status) else {
            app.fail(StashError("stash.item.nameRequired"), title: Phrase("stash.item.statusRefused"))
            return
        }
        item.status = status
        context.saveLogged()
        app.notify(Phrase("stash.assistant.status." + status.rawValue, String(item.position)))
    }

    public static func accepts(_ item: Item, _ status: ItemStatus) -> Bool {
        status != .active || !item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
