import Chrome
import Stash
import SwiftData

@MainActor
enum StockNudge {
    static func run(_ item: Item, by delta: Int, app: AppState, context: ModelContext, appearance: Appearance) {
        app.trace("stock.nudge")
        do {
            try StockEngine.adjust(item, by: delta, context: context)
            app.notify(appearance.format("stash.stock.now", item.quantityText)) { [app] in
                do { try StockEngine.undoLast(item, context: context) } catch { app.fail(error) }
            }
        } catch { app.fail(error) }
    }
}
