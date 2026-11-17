import Foundation
import SwiftData

enum SignalEngine {
    static func review(_ items: [Item]) -> Int {
        items.reduce(0) { count, item in count + (needsReview(item) ? 1 : 0) }
    }

    static func needsReview(_ item: Item) -> Bool {
        item.quantityConfirmed.hasPrefix("Nein") || item.confidence == "niedrig"
    }

    @MainActor
    static func review(in context: ModelContext) -> Int {
        let unsure = FetchDescriptor<Item>(predicate: #Predicate { $0.quantityConfirmed.starts(with: "Nein") })
        let doubtful = FetchDescriptor<Item>(predicate: #Predicate { $0.confidence == "niedrig" && !$0.quantityConfirmed.starts(with: "Nein") })
        return ((try? context.fetchCount(unsure)) ?? 0) + ((try? context.fetchCount(doubtful)) ?? 0)
    }
}
