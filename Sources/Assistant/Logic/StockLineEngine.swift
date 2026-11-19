import Foundation

enum StockLineEngine {
    static func phrase(_ line: StockLine) -> Phrase {
        var parts: [Phrase] = [.raw("\u{2022} #\(line.position) \(line.name): \(line.quantity) \(line.unit)")]
        if line.minimum > 0 { parts.append(.make("assistant.stock.minimum", String(line.minimum))) }
        if line.container.isEmpty == false { parts.append(.raw(", \(line.container)")) }
        return .join(parts, "")
    }
}
