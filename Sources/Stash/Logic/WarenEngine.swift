import Foundation

struct ReorderLine: Equatable {
    enum Reason: String, Equatable { case belowMinimum, project, both }

    let position: Int
    let name: String
    let unit: String
    let quantity: Int
    let minimum: Int
    let target: Int
    let suggested: Int
    let projectShortage: Int
    let reason: Reason
    let manufacturer: String
    let ean: String
    let link: String
}

enum ReorderEngine {
    static let header = ["Pos", "Artikel", "Hersteller", "Bestand", "Einheit", "Mindestbestand", "Sollbestand", "Bestellmenge", "Grund", "Link", "EAN"]

    static func lines(items: [Item], projectShortages: [Int: Int] = [:]) -> [ReorderLine] {
        var result: [ReorderLine] = []
        for item in items.sorted(by: { $0.position < $1.position }) where !item.status.blocksStock {
            let below = item.minQuantity > 0 && item.quantity < item.minQuantity
            let shortage = max(0, projectShortages[item.position] ?? 0)
            guard below || shortage > 0 else { continue }
            let level = max(item.targetQuantity, item.minQuantity)
            let restock = below ? max(0, level - item.quantity) : 0
            let reason: ReorderLine.Reason = below && shortage > 0 ? .both : (below ? .belowMinimum : .project)
            result.append(ReorderLine(
                position: item.position, name: item.name, unit: item.unit, quantity: item.quantity, minimum: item.minQuantity,
                target: item.targetQuantity, suggested: restock + shortage, projectShortage: shortage, reason: reason,
                manufacturer: item.manufacturer, ean: item.ean, link: item.referenceLink.isEmpty ? item.productLink : item.referenceLink))
        }
        return result
    }

    static func rows(_ lines: [ReorderLine]) -> [[String]] {
        lines.map { line in
            [String(line.position), line.name, line.manufacturer, String(line.quantity), line.unit, String(line.minimum),
             String(line.target), String(line.suggested), reasonText(line.reason), line.link, line.ean]
        }
    }

    static func csv(_ lines: [ReorderLine]) -> Data {
        CSV.serialize(header: header, rows: rows(lines))
    }

    static func fileContent(_ lines: [ReorderLine]) -> String {
        func clean(_ text: String) -> String {
            text.replacingOccurrences(of: ";", with: ",").replacingOccurrences(of: "\n", with: " ")
        }
        let all = [header] + rows(lines)
        return all.map { $0.map(clean).joined(separator: ";") }.joined(separator: "\n")
    }

    static func reasonText(_ reason: ReorderLine.Reason) -> String {
        switch reason {
        case .belowMinimum: "unter Mindestbestand"
        case .project: "Projektbedarf"
        case .both: "unter Mindestbestand und Projektbedarf"
        }
    }
}

struct ItemGroup: Equatable {
    let title: String
    let positions: [Int]
}

enum GroupBy: String, CaseIterable, Identifiable {
    case category = "kategorie"
    case subcategory = "unterkategorie"
    case container
    case manufacturer = "hersteller"
    case status
    case custom = "gruppe"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .category: "Kategorie"
        case .subcategory: "Unterkategorie"
        case .container: "Container"
        case .manufacturer: "Hersteller"
        case .status: "Status"
        case .custom: "Gruppe"
        }
    }
}

enum GroupEngine {
    static let customField = "Gruppe"
    static let none = "Ohne Angabe"

    static func key(_ item: Item, by option: GroupBy) -> String {
        let raw: String
        switch option {
        case .category: raw = item.mainCategory
        case .subcategory: raw = [item.mainCategory, item.subcategory].filter { !$0.isEmpty }.joined(separator: " › ")
        case .container: raw = item.container
        case .manufacturer: raw = item.manufacturer
        case .status: raw = item.status.title
        case .custom: raw = item.extraFields[customField] ?? ""
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? none : trimmed
    }

    static func groups(_ items: [Item], by option: GroupBy) -> [ItemGroup] {
        var buckets: [String: [Int]] = [:]
        for item in items.sorted(by: { $0.position < $1.position }) { buckets[key(item, by: option), default: []].append(item.position) }
        let titles = buckets.keys.sorted { lhs, rhs in
            if lhs == none { return false }
            if rhs == none { return true }
            return lhs.localizedStandardCompare(rhs) == .orderedAscending
        }
        return titles.map { ItemGroup(title: $0, positions: buckets[$0] ?? []) }
    }
}

struct AssemblyElectrics: Equatable {
    var voltages: [Double]
    var voltageUnknown: Int
    var currentTotal: Double?
    var currentUnknown: Int
    var parts: Int

    var isEmpty: Bool { voltages.isEmpty && currentTotal == nil && voltageUnknown == parts && currentUnknown == parts }
}

enum AssemblyElectricsEngine {
    static func summary(lines: [BomLine], items: [Item]) -> AssemblyElectrics {
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        var voltages: [Double] = []
        var voltageUnknown = 0
        var current = 0.0
        var currentKnown = 0
        var currentUnknown = 0
        for line in lines where line.qty > 0 {
            let item = byPosition[line.childPosition]
            if let volt = item?.voltageV { if !voltages.contains(volt) { voltages.append(volt) } } else { voltageUnknown += 1 }
            if let amp = item?.currentA { current += amp * Double(line.qty); currentKnown += 1 } else { currentUnknown += 1 }
        }
        return AssemblyElectrics(voltages: voltages.sorted(), voltageUnknown: voltageUnknown,
                                 currentTotal: currentKnown > 0 ? current : nil, currentUnknown: currentUnknown, parts: lines.filter { $0.qty > 0 }.count)
    }

    static func text(_ summary: AssemblyElectrics) -> [(String, String)] {
        var rows: [(String, String)] = []
        let volt = summary.voltages.map { NumberText.format($0) + " V" }.joined(separator: ", ")
        if !volt.isEmpty {
            rows.append(("Spannungen der Teile", volt + (summary.voltageUnknown > 0 ? " · bei \(summary.voltageUnknown) Teilen unbekannt" : "")))
            if summary.voltages.count > 1 { rows.append(("Hinweis", "Die Teile haben verschiedene Spannungen. Verträglichkeit selbst prüfen.")) }
        } else if summary.parts > 0 {
            rows.append(("Spannungen der Teile", "für alle \(summary.parts) Teile unbekannt"))
        }
        if let total = summary.currentTotal {
            rows.append(("Summe der Nennströme", NumberText.format(total) + " A" + (summary.currentUnknown > 0 ? " · ohne \(summary.currentUnknown) Teile mit unbekanntem Strom" : "")))
        } else if summary.parts > 0 {
            rows.append(("Summe der Nennströme", "für alle \(summary.parts) Teile unbekannt"))
        }
        return rows
    }
}
