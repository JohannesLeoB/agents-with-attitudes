import Foundation
import SwiftData

@MainActor
public enum CheckoutEngine {
    public static func checkout(basket: Basket, lines: [BasketLine], items: [Item], recipient: String, note: String,
                         number: Int, context: ModelContext) throws -> Checkout {
        let recipient = recipient.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !recipient.isEmpty else { throw StashError("stash.error.noRecipient") }
        guard !lines.isEmpty else { throw StashError("stash.error.basketEmpty") }

        var resolved: [(Item, BasketLine)] = []
        for line in lines {
            guard line.qty > 0 else { throw StashError("stash.error.lineZero", String(line.position)) }
            guard let item = items.first(where: { $0.position == line.position }) else {
                throw StashError("stash.error.positionGone", String(line.position))
            }
            try StockEngine.check(item)
            guard item.quantity >= line.qty else {
                throw StashError("stash.error.checkoutShort", String(item.position), item.name, String(line.qty), item.quantityText)
            }
            resolved.append((item, line))
        }

        let checkout = Checkout(receiptNumber: number, recipient: recipient,
                              note: note.trimmingCharacters(in: .whitespacesAndNewlines), basketName: basket.name)
        do {
            context.insert(checkout)
            for (item, line) in resolved {
                try StockEngine.apply(item, delta: -line.qty, reason: .outgoing, text: StashText.string("stash.history.checkout", Checkout.label(number), recipient), context: context)
                context.insert(CheckoutLine(checkoutUID: checkout.uid, position: item.position, qty: line.qty, name: item.name))
            }
            for line in lines { context.delete(line) }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        return checkout
    }

    public static func revert(_ checkout: Checkout, lines: [CheckoutLine], items: [Item], context: ModelContext) throws {
        guard !checkout.reverted else { throw StashError("stash.error.checkoutReverted") }
        var resolved: [(Item, CheckoutLine)] = []
        for line in lines {
            guard let item = items.first(where: { $0.position == line.position }) else {
                throw StashError("stash.error.positionGone", String(line.position))
            }
            try StockEngine.check(item)
            resolved.append((item, line))
        }
        do {
            for (item, line) in resolved {
                try StockEngine.apply(item, delta: line.qty, reason: .incoming, text: StashText.string("stash.history.checkoutReturn", Checkout.label(checkout.receiptNumber)), context: context)
            }
            checkout.reverted = true
            checkout.revertedDate = Date()
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
