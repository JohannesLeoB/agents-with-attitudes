import Foundation

enum StockDetailEngine {
    static func lines(_ detail: StockDetail) -> [Phrase] {
        var result: [Phrase] = []
        var head: [Phrase] = [.raw("\u{2022} #\(detail.position) \(detail.name): \(detail.quantity) \(detail.unit)")]
        if detail.minimum > 0 { head.append(.make("assistant.stock.minimum", String(detail.minimum))) }
        if !detail.container.isEmpty { head.append(.raw(", \(detail.container)")) }
        let category = [detail.category, detail.subcategory].filter { !$0.isEmpty }.joined(separator: " \u{203A} ")
        if !category.isEmpty { head.append(.raw(", \(category)")) }
        result.append(.join(head, ""))
        result.append(.make("assistant.stock.item.electrical", unit(detail.voltageV, "V"), unit(detail.currentA, "A")))
        let facts: [(String, String)] = [
            ("assistant.stock.item.fact.parameter", detail.electricalNote), ("assistant.stock.item.fact.manufacturer", detail.manufacturer),
            ("assistant.stock.item.fact.type", detail.modelType), ("assistant.stock.item.fact.form", detail.dimensions),
            ("assistant.stock.item.fact.pitch", unitOrEmpty(detail.pitchMM, "mm")), ("assistant.stock.item.fact.keywords", detail.tags),
            ("assistant.stock.item.fact.material", detail.material), ("assistant.stock.item.fact.color", detail.color),
        ]
        for (key, value) in facts where !value.isEmpty { result.append(.make(key, value)) }
        for key in detail.extras.keys.sorted() { result.append(.raw("\(key): \(detail.extras[key] ?? "")")) }
        return result
    }

    static func linkLine(_ link: StockLink) -> Phrase {
        var text = "\u{2022} \(link.label) #\(link.position)"
        if !link.name.isEmpty { text += " \(link.name)" }
        if !link.note.isEmpty { text += " (\(link.note))" }
        return .raw(text)
    }

    static func pairLines(_ a: StockDetail, _ b: StockDetail, _ comparison: PairComparison) -> [Phrase] {
        let pa = String(a.position), pb = String(b.position)
        var result: [Phrase] = []
        switch comparison.voltage.state {
        case .same: result.append(.make("assistant.stock.pair.voltage.same", pa, dash(a.voltageV, "V"), pb, dash(b.voltageV, "V")))
        case .differs: result.append(.make("assistant.stock.pair.voltage.differs", pa, dash(a.voltageV, "V"), pb, dash(b.voltageV, "V")))
        case .unknown: result.append(.make("assistant.stock.pair.voltage.unknown", pa, dash(a.voltageV, "V"), pb, dash(b.voltageV, "V")))
        }
        result.append(.make("assistant.stock.pair.current", pa, dash(a.currentA, "A"), pb, dash(b.currentA, "A")))
        if comparison.links.isEmpty {
            result.append(.make("assistant.stock.pair.links.none", pa, pb))
        } else {
            result.append(.make("assistant.stock.pair.links", pa, pb))
            result.append(contentsOf: comparison.links.map(linkLine))
        }
        return result
    }

    private static func unit(_ value: Double?, _ unit: String) -> String { dash(value, unit) }

    private static func dash(_ value: Double?, _ unit: String) -> String {
        StockPairEngine.number(value).map { "\($0) \(unit)" } ?? "\u{2013}"
    }

    private static func unitOrEmpty(_ value: Double?, _ unit: String) -> String {
        StockPairEngine.number(value).map { "\($0) \(unit)" } ?? ""
    }
}
