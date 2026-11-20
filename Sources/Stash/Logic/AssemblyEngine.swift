import Foundation
import SwiftData

@MainActor
public enum AssemblyEngine {
    public static func buildable(lines: [BomLine], items: [Item]) -> Int {
        guard !lines.isEmpty else { return 0 }
        var result = Int.max
        for line in lines {
            guard line.qty > 0, let child = items.first(where: { $0.position == line.childPosition }) else { return 0 }
            result = min(result, child.quantity / line.qty)
        }
        return result == Int.max ? 0 : result
    }

    public static func fabricate(parent: Item, count: Int, lines: [BomLine], items: [Item], context: ModelContext) throws {
        guard count > 0 else { throw StashError("stash.error.countBelowOne") }
        guard !lines.isEmpty else { throw StashError("stash.error.noBom", String(parent.position)) }
        try StockEngine.check(parent)
        var needs: [(Item, Int)] = []
        for line in lines {
            guard let child = items.first(where: { $0.position == line.childPosition }) else {
                throw StashError("stash.error.bomPartGone", String(line.childPosition))
            }
            try StockEngine.check(child)
            let need = line.qty * count
            guard child.quantity >= need else {
                throw StashError("stash.error.buildShort", String(count), String(child.position), child.name, String(need - child.quantity), child.unit,
                                 String(child.quantity), String(need))
            }
            needs.append((child, need))
        }
        try context.change {
            for (child, need) in needs {
                try StockEngine.apply(child, delta: -need, reason: .outgoing, text: StashText.string("stash.history.assemblyUsed", String(parent.position)), context: context)
            }
            try StockEngine.apply(parent, delta: count, reason: .incoming, text: StashText.string("stash.history.assemblyBuilt", String(count)), context: context)
        }
    }
}
