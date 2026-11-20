import Foundation
import SwiftData

public enum DropTarget: Hashable {
    case category(String)
    case subcategory(String, String)
    case container(String)
    case basket(UUID)
    case project(UUID)
}

public struct DropOutcome {
    public let changed: Int
    public let unchanged: Int
    public let message: Phrase
    public let undo: (() -> Void)?
}

@MainActor
public enum DropEngine {
    public static func apply(positions: [Int], to target: DropTarget, items: [Item], baskets: [Basket], basketLines: [BasketLine],
                      projects: [Project], projectLines: [ProjectLine], context: ModelContext) throws -> DropOutcome {
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<Int>()
        let chosen = positions.filter { seen.insert($0).inserted }.compactMap { byPosition[$0] }
        guard !chosen.isEmpty else { throw StashError("stash.error.dropUnknown") }
        switch target {
        case .category(let name):
            return move(chosen, label: name, already: { $0.mainCategory == name }, set: { $0.mainCategory = name; $0.subcategory = "" }, context: context)
        case .subcategory(let main, let sub):
            return move(chosen, label: "\(main) \u{203A} \(sub)", already: { $0.mainCategory == main && $0.subcategory == sub },
                        set: { $0.mainCategory = main; $0.subcategory = sub }, context: context)
        case .container(let name):
            return move(chosen, label: name, already: { $0.container == name }, set: { $0.container = name }, context: context)
        case .basket(let uid):
            guard let basket = baskets.first(where: { $0.uid == uid }) else { throw StashError("stash.error.basketGone") }
            return try addToBasket(chosen, basket: basket, lines: basketLines, context: context)
        case .project(let uid):
            guard let project = projects.first(where: { $0.uid == uid }) else { throw StashError("stash.error.projectGone") }
            if project.status == .done { throw StashError("stash.error.projectDone") }
            return try addToProject(chosen, project: project, lines: projectLines, context: context)
        }
    }

    private static func move(_ items: [Item], label: String, already: (Item) -> Bool, set: (Item) -> Void, context: ModelContext) -> DropOutcome {
        let todo = items.filter { !already($0) }
        let before = todo.map { ($0, $0.mainCategory, $0.subcategory, $0.container) }
        for item in todo { set(item) }
        context.saveLogged()
        let unchanged = items.count - todo.count
        guard !todo.isEmpty else {
            return DropOutcome(changed: 0, unchanged: unchanged, message: items.count == 1 ? Phrase("stash.drop.already.one", String(items[0].position), label) : Phrase("stash.drop.already", label), undo: nil)
        }
        let message = todo.count == 1 ? Phrase("stash.drop.moved.one", String(todo[0].position), label) : Phrase("stash.drop.moved", String(todo.count), label)
        return DropOutcome(changed: todo.count, unchanged: unchanged, message: message, undo: {
            for (item, category, sub, container) in before { item.mainCategory = category; item.subcategory = sub; item.container = container }
            context.saveLogged()
        })
    }

    private static func addToBasket(_ items: [Item], basket: Basket, lines: [BasketLine], context: ModelContext) throws -> DropOutcome {
        var created: [BasketLine] = []
        var raised: [BasketLine] = []
        for item in items {
            if let line = lines.first(where: { $0.basketUID == basket.uid && $0.position == item.position }) {
                line.qty += 1
                raised.append(line)
            } else {
                let line = BasketLine(basketUID: basket.uid, position: item.position, qty: 1)
                context.insert(line)
                created.append(line)
            }
        }
        context.saveLogged()
        let message = items.count == 1 ? Phrase("stash.drop.basket.one", String(items[0].position), basket.name)
            : Phrase("stash.drop.basket", String(items.count), basket.name)
        return DropOutcome(changed: items.count, unchanged: 0, message: message, undo: {
            for line in raised { line.qty = max(1, line.qty - 1) }
            for line in created { context.delete(line) }
            context.saveLogged()
        })
    }

    private static func addToProject(_ items: [Item], project: Project, lines: [ProjectLine], context: ModelContext) throws -> DropOutcome {
        var pending = lines
        var created: [ProjectLine] = []
        var raised: [ProjectLine] = []
        for item in items {
            let existed = pending.contains { $0.projectUID == project.uid && $0.position == item.position && $0.assemblyPosition == 0 && $0.state == .need }
            let line = try ProjectEngine.addItem(to: project, position: item.position, qty: 1, lines: pending, context: context)
            if existed { raised.append(line) } else { created.append(line); pending.append(line) }
        }
        context.saveLogged()
        let name = project.title(unnamed: "")
        let message = items.count == 1 ? Phrase("stash.drop.project.one", String(items[0].position), name)
            : Phrase("stash.drop.project", String(items.count), name)
        return DropOutcome(changed: items.count, unchanged: 0, message: message, undo: {
            for line in raised { line.qty = max(1, line.qty - 1) }
            for line in created { context.delete(line) }
            context.saveLogged()
        })
    }
}
