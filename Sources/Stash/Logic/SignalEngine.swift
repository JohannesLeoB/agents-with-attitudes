import Foundation

enum SignalEngine {
    static func review(_ items: [Item]) -> Int {
        items.reduce(0) { count, item in count + (needsReview(item) ? 1 : 0) }
    }

    static func needsReview(_ item: Item) -> Bool {
        item.quantityConfirmed.hasPrefix("Nein") || item.confidence == "niedrig"
    }
}
