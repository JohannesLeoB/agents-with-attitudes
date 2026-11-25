import Core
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

    public static func lines(_ summary: AssemblyElectrics) -> [(label: Phrase, value: Phrase)] {
        var rows: [(label: Phrase, value: Phrase)] = []
        let volt = summary.voltages.map { Format.measure($0, UnitElectricPotentialDifference.volts) }.joined(separator: ", ")
        let voltages = Phrase("stash.electrics.voltages")
        let currents = Phrase("stash.electrics.currents")
        if !volt.isEmpty {
            rows.append((voltages, summary.voltageUnknown > 0 ? Phrase("stash.electrics.voltagesSome", count: summary.voltageUnknown, volt) : .plain(volt)))
            if summary.voltages.count > 1 { rows.append((Phrase("stash.electrics.hint"), Phrase("stash.electrics.mixed"))) }
        } else if summary.parts > 0 {
            rows.append((voltages, Phrase("stash.electrics.unknownAll", String(summary.parts))))
        }
        if let total = summary.currentTotal {
            let amps = Format.measure(total, UnitElectricCurrent.amperes)
            rows.append((currents, summary.currentUnknown > 0 ? Phrase("stash.electrics.currentsSome", count: summary.currentUnknown, amps) : .plain(amps)))
        } else if summary.parts > 0 {
            rows.append((currents, Phrase("stash.electrics.unknownAll", String(summary.parts))))
        }
        return rows
    }
}
