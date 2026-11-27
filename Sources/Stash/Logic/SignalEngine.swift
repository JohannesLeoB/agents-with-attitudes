import Foundation
import SwiftData

public enum SignalEngine {
    @MainActor
    public static func review(in context: ModelContext) -> Int {
        let mark = Item.estimatedMark
        let unsure = FetchDescriptor<Item>(predicate: #Predicate { $0.quantityConfirmed.starts(with: mark) })
        let low = ItemConfidence.low.rawValue
        let doubtful = FetchDescriptor<Item>(predicate: #Predicate { $0.confidence == low && !$0.quantityConfirmed.starts(with: mark) })
        return ((try? context.fetchCount(unsure)) ?? 0) + ((try? context.fetchCount(doubtful)) ?? 0)
    }
}
