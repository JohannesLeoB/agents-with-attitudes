import Shell
import SwiftUI

public enum MainCategory: String, CaseIterable, Identifiable {
    case electronics = "Elektronik"
    case electrical = "Elektrotechnik"
    case lighting = "Lichttechnik"
    case tools = "Werkzeug"
    case fasteners = "Befestigung"
    case consumables = "Verbrauchsmaterial"
    case storage = "Aufbewahrung"

    public var id: String { rawValue }

    public var icon: Icon {
        switch self {
        case .electronics: .cpu
        case .electrical: .bolt
        case .lighting: .lightbulb
        case .tools: .tools
        case .fasteners: .system
        case .consumables: .drop
        case .storage: .box
        }
    }

    public static func icon(for raw: String) -> Icon { MainCategory(rawValue: raw)?.icon ?? .folder }
}
