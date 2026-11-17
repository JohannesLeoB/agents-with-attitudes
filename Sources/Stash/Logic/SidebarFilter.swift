import Foundation

public enum SidebarFilter: Hashable {
    case all
    case category(String)
    case subcategory(String, String)
    case container(String)
    case status(ItemStatus)
    case withVoltage
    case uncertainQuantity
    case lowConfidence
    case defect
    case belowMinimum
    case check(PackCheck)

    public var title: String {
        switch self {
        case .all: "Alle Artikel"
        case .category(let name), .container(let name): name
        case .subcategory(_, let name): name
        case .status(let status): status.title
        case .withVoltage: "Mit Spannungsangabe"
        case .uncertainQuantity: "Menge geschätzt"
        case .lowConfidence: "Niedrige Konfidenz"
        case .defect: "Defekt"
        case .belowMinimum: "Unter Mindestbestand"
        case .check(let check): check.text
        }
    }

    public var symbol: String {
        switch self {
        case .all: "square.grid.2x2"
        case .category(let name), .subcategory(let name, _): MainCategory.symbol(for: name)
        case .container: "shippingbox"
        case .status(let status): status.symbol
        case .withVoltage: "bolt"
        case .uncertainQuantity: "plusminus"
        case .lowConfidence: "questionmark.circle"
        case .defect: "exclamationmark.triangle"
        case .belowMinimum: "arrow.down.to.line"
        case .check: "checkmark.circle"
        }
    }

    public var wantsAttention: Bool {
        switch self {
        case .belowMinimum, .defect, .check: true
        default: false
        }
    }

    public func matches(_ item: Item) -> Bool {
        switch self {
        case .all: true
        case .category(let name): item.mainCategory == name
        case .subcategory(let main, let sub): item.mainCategory == main && item.subcategory == sub
        case .container(let name): item.container == name
        case .status(let status): item.status == status
        case .withVoltage: item.voltageV != nil
        case .uncertainQuantity: !item.isQuantityConfirmed
        case .lowConfidence: item.confidence == "niedrig"
        case .defect: item.condition == "defekt"
        case .belowMinimum: item.isBelowMinimum
        case .check(let check): PackRuleEngine.holds(check.condition, for: item, image: check.image)
        }
    }
}
