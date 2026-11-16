import Foundation
import SwiftData

@MainActor
enum CustomOrderEngine {
    static func arrange(_ visible: [Int], all items: [Item], seenAs basis: SortOption, context: ModelContext) -> (() -> Void)? {
        let full = items.sorted { basis.areInIncreasingOrder($0, $1) }.map(\.position)
        let placed = DragModel.placing(visible, into: full)
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        let before = items.map { ($0, $0.customRank) }
        var changed = false
        for (index, position) in placed.enumerated() {
            guard let item = byPosition[position], item.customRank != index + 1 else { continue }
            item.customRank = index + 1
            changed = true
        }
        guard changed else { return nil }
        context.saveLogged()
        return {
            for (item, rank) in before where item.customRank != rank { item.customRank = rank }
            context.saveLogged()
        }
    }
}
