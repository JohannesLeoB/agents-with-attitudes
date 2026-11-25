import Chrome
import Foundation
import SwiftData

@MainActor
public enum CustomOrderEngine {
    public static func arrange(_ visible: [Int], all items: [Item], seenAs basis: SortOption, context: ModelContext) -> (() -> Void)? {
        let full = items.sorted { basis.areInIncreasingOrder($0, $1) }.map(\.position)
        let placed = DragModel.placing(visible, into: full)
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        var before: [(item: Item, rank: Int)] = []
        for (index, position) in placed.enumerated() {
            guard let item = byPosition[position], item.customRank != index + 1 else { continue }
            before.append((item, item.customRank))
            item.customRank = index + 1
        }
        guard !before.isEmpty else { return nil }
        context.saveLogged()
        return {
            for (item, rank) in before where item.modelContext != nil && !item.isDeleted && item.customRank != rank {
                item.customRank = rank
            }
            context.saveLogged()
        }
    }
}
