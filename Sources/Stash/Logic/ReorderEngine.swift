import Foundation

public enum ReorderEngine {
    public static let header = ["Pos", "Artikel", "Hersteller", "Bestand", "Einheit", "Mindestbestand", "Sollbestand", "Bestellmenge", "Grund", "Link", "EAN"]

    public static func lines(items: [Item], projectShortages: [Int: Int] = [:]) -> [ReorderLine] {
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

    public static func rows(_ lines: [ReorderLine]) -> [[String]] {
        lines.map { line in
            [String(line.position), line.name, line.manufacturer, String(line.quantity), line.unit, String(line.minimum),
             String(line.target), String(line.suggested), reasonText(line.reason), line.link, line.ean]
        }
    }

    public static func csv(_ lines: [ReorderLine]) -> Data {
        CSV.serialize(header: header, rows: rows(lines))
    }

    public static func fileContent(_ lines: [ReorderLine]) -> String {
        func clean(_ text: String) -> String {
            text.replacingOccurrences(of: ";", with: ",").replacingOccurrences(of: "\n", with: " ")
        }
        let all = [header] + rows(lines)
        return all.map { $0.map(clean).joined(separator: ";") }.joined(separator: "\n")
    }

    public static func reasonText(_ reason: ReorderLine.Reason) -> String {
        switch reason {
        case .belowMinimum: "unter Mindestbestand"
        case .project: "Projektbedarf"
        case .both: "unter Mindestbestand und Projektbedarf"
        }
    }
}
