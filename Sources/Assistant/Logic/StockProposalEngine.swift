import Foundation

struct StockProposalLine: Equatable {
    let position: Int
    let name: String
    let unit: String
    let qty: Int
    let available: Int

    var shortage: Int { max(0, qty - available) }
}

enum StockProposalEngine {
    static let header = "Projekt;Nummer;Pos;Menge;Baugruppe"

    static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: ";", with: ",").replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
    }

    static func parse(_ text: String) -> (parts: [(position: Int, qty: Int)], rejected: [String]) {
        var parts: [(position: Int, qty: Int)] = []
        var rejected: [String] = []
        for token in text.components(separatedBy: CharacterSet(charactersIn: ",;\n")) {
            let trimmed = token.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            let pieces = trimmed.split(whereSeparator: { ":xX\u{00D7}".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }
            guard pieces.count == 2,
                  let position = Int(pieces[0].replacingOccurrences(of: "IN-", with: "").replacingOccurrences(of: "#", with: "")),
                  let qty = Int(pieces[1]), qty > 0, position > 0 else {
                rejected.append(trimmed)
                continue
            }
            if let index = parts.firstIndex(where: { $0.position == position }) {
                parts[index] = (position, parts[index].qty + qty)
            } else {
                parts.append((position, qty))
            }
        }
        return (parts, rejected)
    }

    static func content(name: String, number: String, lines: [StockProposalLine]) -> String {
        let rows = lines.map { "\(clean(name));\(clean(number));\($0.position);\($0.qty);" }
        return ([header] + rows).joined(separator: "\n")
    }

    static func fileName(_ name: String) -> String {
        let base = name.lowercased().map { $0.isLetter || $0.isNumber ? String($0) : "-" }.joined()
            .split(separator: "-", omittingEmptySubsequences: true).joined(separator: "-")
        return "projekt-" + (base.isEmpty ? "ohne-namen" : String(base.prefix(40)))
    }
}
