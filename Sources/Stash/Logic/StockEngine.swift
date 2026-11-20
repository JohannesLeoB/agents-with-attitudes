import Foundation
import SwiftData

@MainActor
public enum StockEngine {
    public nonisolated static var defaultWho: String { StashText.string("stash.history.me") }

    public static func check(_ item: Item) throws {
        if item.status.blocksStock {
            throw StashError("stash.error.stockLocked." + item.status.rawValue, String(item.position))
        }
    }

    public static func target(of item: Item, delta: Int) throws -> Int {
        try check(item)
        guard delta != 0 else { throw StashError("stash.error.zeroChange") }
        let target = item.quantity + delta
        guard target >= 0 else {
            throw StashError("stash.error.belowZero", String(item.position), item.quantityText)
        }
        return target
    }

    public static func apply(_ item: Item, delta: Int, reason: StockReason, text: String = "", who: String = defaultWho,
                      isUndo: Bool = false, context: ModelContext) throws {
        let target = try target(of: item, delta: delta)
        item.quantity = target
        context.insert(StockEntry(itemPosition: item.position, who: who, reason: reason, text: text, delta: delta, after: target, isUndo: isUndo))
    }

    public static func adjust(_ item: Item, by delta: Int, reason: StockReason? = nil, text: String = "", who: String = defaultWho,
                              context: ModelContext) throws {
        _ = try target(of: item, delta: delta)
        try context.change { try apply(item, delta: delta, reason: reason ?? .of(delta), text: text, who: who, context: context) }
    }

    public static func set(_ item: Item, to target: Int, reason: StockReason = .correction, text: String = "", context: ModelContext) throws {
        guard target >= 0 else { throw StashError("stash.error.negativeTarget") }
        try adjust(item, by: target - item.quantity, reason: reason, text: text, context: context)
    }

    public static func undoLast(_ item: Item, context: ModelContext) throws {
        let position = item.position
        let descriptor = FetchDescriptor<StockEntry>(
            predicate: #Predicate { $0.itemPosition == position },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        let entries = try context.fetch(descriptor)
        guard let last = entries.first(where: { !$0.reverted && !$0.isUndo }) else {
            throw StashError("stash.error.nothingToUndo")
        }
        _ = try target(of: item, delta: -last.delta)
        try context.change {
            try apply(item, delta: -last.delta, reason: .correction, text: last.text.isEmpty ? StashText.string("stash.history.undo") : StashText.string("stash.history.undoOf", last.text),
                      isUndo: true, context: context)
            last.reverted = true
        }
    }
}
