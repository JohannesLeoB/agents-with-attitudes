import Foundation
import SwiftData

public enum SignalEngine {
    @MainActor
    public static func review(in context: ModelContext) -> Int {
        let unsure = FetchDescriptor<Item>(predicate: #Predicate { $0.quantityConfirmed.starts(with: "Nein") })
        let doubtful = FetchDescriptor<Item>(predicate: #Predicate { $0.confidence == "niedrig" && !$0.quantityConfirmed.starts(with: "Nein") })
        return ((try? context.fetchCount(unsure)) ?? 0) + ((try? context.fetchCount(doubtful)) ?? 0)
    }
}
