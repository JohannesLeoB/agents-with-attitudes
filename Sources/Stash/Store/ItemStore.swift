import Foundation
import SwiftData

@MainActor
public enum ItemStore {
    public static func fresh(after items: [Item], status: ItemStatus) -> Item {
        let item = Item(position: (items.map(\.position).max() ?? 0) + 1)
        item.status = status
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
        let title = item.name
        func found<T: PersistentModel>(_ predicate: Predicate<T>) -> [T]? {
            context.fetchLogged(FetchDescriptor<T>(predicate: predicate), "item.delete")
        }
        let kept: DatasetRows
        do { kept = DatasetFileEngine.rows(touching: position, in: try DatasetFileEngine.tables(of: context)) } catch {
            return app.fail(error, title: Phrase(ModelContext.readStoppedKey))
        }
        guard let relations = found(#Predicate<Relation> { $0.positionA == position || $0.positionB == position }),
              let parts = found(#Predicate<BomLine> { $0.parentPosition == position || $0.childPosition == position }),
              let lines = found(#Predicate<BasketLine> { $0.position == position }),
              let history = found(#Predicate<StockEntry> { $0.itemPosition == position }),
              let planned = found(#Predicate<ProjectLine> { $0.position == position }),
              let attachments = found(#Predicate<Attachment> { $0.itemPosition == position }) else { return }
        let files = attachments.map(\.filename)
        for entry in relations { context.delete(entry) }
        for entry in parts { context.delete(entry) }
        for entry in lines { context.delete(entry) }
        for entry in history { context.delete(entry) }
        for entry in planned { context.delete(entry) }
        for attachment in attachments { context.delete(attachment) }
        app.close(position)
        context.delete(item)
        guard context.saveLogged() else { return }
        let aside = AsideStore(beside: app.attachments.folder)
        let note = aside.keep(kept, position: position)
        var moved: [String] = []
        for file in files {
            do {
                try aside.move(file, from: app.attachments.folder)
                moved.append(file)
            } catch {
                app.fail(error, title: Phrase("stash.media.attach.unremoved"))
            }
        }
        app.notify(Phrase("stash.item.deleted", title.isEmpty ? String(position) : title)) {
            restore(kept, files: moved, note: note, aside: aside, context: context, app: app)
        }
    }

    static func restore(_ rows: DatasetRows, files: [String], note: URL?, aside: AsideStore, context: ModelContext, app: StashState) {
        app.trace("item.restore")
        guard let position = rows[DatasetTable.items.rawValue]?.first.flatMap({ Int($0["Pos"] ?? "") }) else {
            return app.fail(StashError("stash.item.unrestored"), title: Phrase("stash.item.unrestored"))
        }
        guard let taken = context.fetchLogged(FetchDescriptor<Item>(predicate: #Predicate { $0.position == position }), "item.restore"),
              let all = context.fetchLogged(FetchDescriptor<Item>(), "item.restore") else { return }
        let free = taken.isEmpty ? position : (all.map(\.position).max() ?? position) + 1
        let placed = free == position ? rows : DatasetFileEngine.rows(rows, moving: position, to: free)
        do {
            try DatasetFileEngine.restore(placed, into: context)
        } catch {
            context.rollback()
            return app.fail(error, title: Phrase("stash.item.unrestored"))
        }
        guard context.saveLogged() else { return }
        for file in files {
            do { try aside.move(file, to: app.attachments.folder) } catch { app.fail(error, title: Phrase("stash.item.unrestored")) }
        }
        aside.drop(note)
        app.select(free)
        if free != position { app.notify(Phrase("stash.item.restoredElsewhere", String(free), String(position))) }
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
