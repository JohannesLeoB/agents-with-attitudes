import Chrome
import Design
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct StashDropper {
    let items: [Item]
    let baskets: [Basket]
    let basketLines: [BasketLine]
    let projects: [Project]
    let projectLines: [ProjectLine]
    let context: ModelContext
    let app: AppState

    func drop(_ positions: [Int], on target: DropTarget) -> Bool {
        app.trace("item.drop")
        do {
            let outcome = try DropEngine.apply(positions: positions, to: target, items: items, baskets: baskets, basketLines: basketLines,
                                               projects: projects, projectLines: projectLines, context: context)
            app.notify(outcome.message, undo: outcome.undo)
            return outcome.changed > 0
        } catch {
            app.fail(error, title: "Ablegen nicht möglich")
            return false
        }
    }
}
