import Foundation

enum CarryforwardRule {
    static let forbiddenContexts = ["übertrag", "uebertrag", "nettobetrag", "gesamtbetrag", "mehrwertsteuer", "mwst", "bruttobetrag", "endbetrag", "zwischensumme", "summe"]

    static func isForbiddenContext(_ text: String) -> Bool {
        let lower = text.lowercased()
        return forbiddenContexts.contains { lower.contains($0) }
    }
}
