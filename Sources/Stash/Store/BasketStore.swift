import Foundation
import SwiftData

@MainActor
public enum BasketStore {
    @discardableResult
    public static func create(named name: String, context: ModelContext) -> Basket {
        let basket = Basket(name: name)
        context.insert(basket)
        context.saveLogged()
        return basket
    }

    public static func delete(_ basket: Basket, context: ModelContext) {
        let uid = basket.uid
        guard let lines = context.fetchLogged(FetchDescriptor<BasketLine>(predicate: #Predicate<BasketLine> { $0.basketUID == uid }), "basket.delete") else { return }
        for line in lines { context.delete(line) }
        context.delete(basket)
        context.saveLogged()
    }

    public static func add(_ item: Item, to basket: Basket, qty: Int = 1, context: ModelContext) {
        let uid = basket.uid
        let position = item.position
        guard let existing = context.fetchLogged(FetchDescriptor<BasketLine>(
            predicate: #Predicate<BasketLine> { $0.basketUID == uid && $0.position == position }), "basket.add") else { return }
        if let line = existing.first {
            line.qty += qty
        } else {
            context.insert(BasketLine(basketUID: basket.uid, position: item.position, qty: qty))
        }
        context.saveLogged()
    }
}
