import SwiftUI

enum MainCategory: String, CaseIterable, Identifiable {
    case electronics = "Elektronik"
    case electrical = "Elektrotechnik"
    case lighting = "Lichttechnik"
    case tools = "Werkzeug"
    case fasteners = "Befestigung"
    case consumables = "Verbrauchsmaterial"
    case storage = "Aufbewahrung"

    var id: String { rawValue }

    var color: Color { Tok.C.mark }

    var symbol: String {
        switch self {
        case .electronics: "cpu"
        case .electrical: "bolt.horizontal"
        case .lighting: "lightbulb"
        case .tools: "wrench.and.screwdriver"
        case .fasteners: "gearshape"
        case .consumables: "drop"
        case .storage: "shippingbox"
        }
    }

    static func color(for raw: String) -> Color { Tok.C.mark }
    static func symbol(for raw: String) -> String { MainCategory(rawValue: raw)?.symbol ?? "questionmark.folder" }
}
