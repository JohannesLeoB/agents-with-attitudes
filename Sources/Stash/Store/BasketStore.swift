import Foundation
import SwiftData

@MainActor
public enum BasketStore {
    public static func add(_ item: Item, to basket: Basket, qty: Int = 1, context: ModelContext) {
        let uid = basket.uid
        let position = item.position
        let existing = (try? context.fetch(FetchDescriptor<BasketLine>(
            predicate: #Predicate<BasketLine> { $0.basketUID == uid && $0.position == position }))) ?? []
        if let line = existing.first {
            line.qty += qty
        } else {
            context.insert(BasketLine(basketUID: basket.uid, position: item.position, qty: qty))
        }
        context.saveLogged()
    }
}
