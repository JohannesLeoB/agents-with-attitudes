import Foundation
import SwiftData

public enum StashError: LocalizedError {
    case blocked(String)
    case insufficient(String)
    case invalid(String)

    public var errorDescription: String? {
        switch self {
        case .blocked(let text), .insufficient(let text), .invalid(let text): text
        }
    }
}

@MainActor
public enum StockEngine {
    public nonisolated static let defaultWho = "Ich"

    public static func check(_ item: Item) throws {
        if item.status.blocksStock {
            throw StashError.blocked("Pos \(item.position) ist \(item.status.title.lowercased()). Bestand und Ausgabe sind gesperrt.")
        }
    }

    public static func apply(_ item: Item, delta: Int, reason: StockReason, text: String = "", who: String = defaultWho,
                      isUndo: Bool = false, context: ModelContext) throws {
        try check(item)
        guard delta != 0 else { throw StashError.invalid("Die Änderung ist 0.") }
        let target = item.quantity + delta
        guard target >= 0 else {
            throw StashError.insufficient("Pos \(item.position) hat \(item.quantity) \(item.unit). Die Buchung würde den Bestand unter 0 senken.")
        }
        item.quantity = target
        context.insert(StockEntry(itemPosition: item.position, who: who, reason: reason, text: text, delta: delta, after: target, isUndo: isUndo))
    }

    public static func adjust(_ item: Item, by delta: Int, reason: StockReason? = nil, text: String = "", who: String = defaultWho,
                              context: ModelContext) throws {
        try apply(item, delta: delta, reason: reason ?? .of(delta), text: text, who: who, context: context)
        try context.save()
    }

    public static func set(_ item: Item, to target: Int, reason: StockReason = .correction, text: String = "", context: ModelContext) throws {
        guard target >= 0 else { throw StashError.invalid("Der Zielbestand ist negativ.") }
        try adjust(item, by: target - item.quantity, reason: reason, text: text, context: context)
    }

    public static func undoLast(_ item: Item, context: ModelContext) throws {
        let position = item.position
        var descriptor = FetchDescriptor<StockEntry>(
            predicate: #Predicate { $0.itemPosition == position },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        descriptor.fetchLimit = 200
        let entries = try context.fetch(descriptor)
        guard let last = entries.first(where: { !$0.reverted && !$0.isUndo }) else {
            throw StashError.invalid("Es gibt keine Buchung, die sich rückgängig machen lässt.")
        }
        try apply(item, delta: -last.delta, reason: .correction, text: last.text.isEmpty ? "Rückgängig" : "Rückgängig: \(last.text)",
                  isUndo: true, context: context)
        last.reverted = true
        try context.save()
    }
}

@MainActor
public enum AssemblyEngine {
    public static func buildable(lines: [BomLine], items: [Item]) -> Int {
        guard !lines.isEmpty else { return 0 }
        var result = Int.max
        for line in lines {
            guard line.qty > 0, let child = items.first(where: { $0.position == line.childPosition }) else { return 0 }
            result = min(result, child.quantity / line.qty)
        }
        return result == Int.max ? 0 : result
    }

    public static func fabricate(parent: Item, count: Int, lines: [BomLine], items: [Item], context: ModelContext) throws {
        guard count > 0 else { throw StashError.invalid("Die Anzahl ist kleiner als 1.") }
        guard !lines.isEmpty else { throw StashError.invalid("Die Baugruppe hat keine Stückliste.") }
        try StockEngine.check(parent)
        var needs: [(Item, Int)] = []
        for line in lines {
            guard let child = items.first(where: { $0.position == line.childPosition }) else {
                throw StashError.invalid("Teil Pos \(line.childPosition) der Stückliste existiert nicht mehr.")
            }
            try StockEngine.check(child)
            let need = line.qty * count
            guard child.quantity >= need else {
                throw StashError.insufficient("Für \(count)× fehlen von Pos \(child.position) „\(child.name)“ \(need - child.quantity) \(child.unit) (vorhanden \(child.quantity), nötig \(need)).")
            }
            needs.append((child, need))
        }
        for (child, need) in needs {
            try StockEngine.apply(child, delta: -need, reason: .outgoing, text: "Verbraucht für Fertigung von Pos \(parent.position)", context: context)
        }
        try StockEngine.apply(parent, delta: count, reason: .incoming, text: "Gefertigt aus Stückliste (\(count)×)", context: context)
        try context.save()
    }
}

@MainActor
public enum CheckoutEngine {
    public static func checkout(basket: Basket, lines: [BasketLine], items: [Item], recipient: String, note: String,
                         nextReceiptNumber: Int, context: ModelContext) throws -> Checkout {
        let recipient = recipient.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !recipient.isEmpty else { throw StashError.invalid("Bitte einen Empfänger angeben.") }
        guard !lines.isEmpty else { throw StashError.invalid("Der Korb ist leer.") }

        var resolved: [(Item, BasketLine)] = []
        for line in lines {
            guard line.qty > 0 else { throw StashError.invalid("Menge bei Pos \(line.position) ist 0.") }
            guard let item = items.first(where: { $0.position == line.position }) else {
                throw StashError.invalid("Pos \(line.position) existiert nicht mehr.")
            }
            try StockEngine.check(item)
            guard item.quantity >= line.qty else {
                throw StashError.insufficient("Pos \(item.position) „\(item.name)“: gewünscht \(line.qty), vorhanden \(item.quantity) \(item.unit).")
            }
            resolved.append((item, line))
        }

        let checkout = Checkout(receiptNumber: nextReceiptNumber, recipient: recipient,
                              note: note.trimmingCharacters(in: .whitespacesAndNewlines), basketName: basket.name)
        context.insert(checkout)
        for (item, line) in resolved {
            try StockEngine.apply(item, delta: -line.qty, reason: .outgoing, text: "Ausgabe Beleg \(nextReceiptNumber) an \(recipient)", context: context)
            context.insert(CheckoutLine(checkoutUID: checkout.uid, position: item.position, qty: line.qty, name: item.name))
        }
        for line in lines { context.delete(line) }
        try context.save()
        return checkout
    }

    public static func revert(_ checkout: Checkout, lines: [CheckoutLine], items: [Item], context: ModelContext) throws {
        guard !checkout.reverted else { throw StashError.invalid("Dieser Beleg ist schon zurückgebucht.") }
        var resolved: [(Item, CheckoutLine)] = []
        for line in lines {
            guard let item = items.first(where: { $0.position == line.position }) else {
                throw StashError.invalid("Pos \(line.position) existiert nicht mehr. Rückbuchung nicht möglich.")
            }
            try StockEngine.check(item)
            resolved.append((item, line))
        }
        for (item, line) in resolved {
            try StockEngine.apply(item, delta: line.qty, reason: .incoming, text: "Rückbuchung Beleg \(checkout.receiptNumber)", context: context)
        }
        checkout.reverted = true
        checkout.revertedDate = Date()
        try context.save()
    }

    public static func receipt(_ checkout: Checkout, lines: [CheckoutLine], items: [Item]) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        var output = [
            "DIY Stash · Beleg \(String(format: "%04d", checkout.receiptNumber))",
            "Datum: \(formatter.string(from: checkout.date))",
            "Empfänger: \(checkout.recipient)"
        ]
        if !checkout.basketName.isEmpty { output.append("Korb: \(checkout.basketName)") }
        if !checkout.note.isEmpty { output.append("Notiz: \(checkout.note)") }
        output.append(String(repeating: "-", count: 48))
        for line in lines.sorted(by: { $0.position < $1.position }) {
            let unit = items.first(where: { $0.position == line.position })?.unit ?? ""
            output.append("\(line.qty) \(unit) · \(String(format: "IN-%03d", line.position)) · \(line.name)")
        }
        if checkout.reverted, let date = checkout.revertedDate {
            output.append(String(repeating: "-", count: 48))
            output.append("Zurückgebucht am \(formatter.string(from: date))")
        }
        return output.joined(separator: "\n") + "\n"
    }
}

public enum DuplicateEngine {
    private static func normalized(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    public static func matches(for item: Item, in items: [Item]) -> [Item] {
        let name = normalized(item.name)
        let ean = normalized(item.ean)
        let number = normalized(item.manufacturerNumber)
        let maker = normalized(item.manufacturer)
        return items.filter { other in
            guard other.position != item.position else { return false }
            if !name.isEmpty, normalized(other.name) == name { return true }
            if !ean.isEmpty, normalized(other.ean) == ean { return true }
            if !number.isEmpty, normalized(other.manufacturerNumber) == number, normalized(other.manufacturer) == maker { return true }
            return false
        }
    }
}
