import Foundation

public enum AssemblyElectricsEngine {
    public static func summary(lines: [BomLine], items: [Item]) -> AssemblyElectrics {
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

    public static func text(_ summary: AssemblyElectrics) -> [(String, String)] {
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
