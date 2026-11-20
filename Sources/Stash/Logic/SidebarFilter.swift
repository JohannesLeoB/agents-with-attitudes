import Chrome
import Foundation
import Shell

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
    case withoutPicture
    case check(PackCheck)

    @MainActor
    public func title(_ appearance: Appearance) -> String {
        switch self {
        case .category(let name), .container(let name): name
        case .subcategory(_, let name): name
        case .status(let status): appearance.string(status.key)
        case .check(let check): check.text
        case .all: appearance.string("stash.filter.all")
        case .withVoltage: appearance.string("stash.filter.withVoltage")
        case .uncertainQuantity: appearance.string("stash.filter.uncertainQuantity")
        case .lowConfidence: appearance.string("stash.filter.lowConfidence")
        case .defect: appearance.string("stash.filter.defect")
        case .belowMinimum: appearance.string("stash.filter.belowMinimum")
        case .withoutPicture: appearance.string("stash.filter.withoutPicture")
        }
    }

    public var icon: Icon {
        switch self {
        case .all: .grid
        case .category(let name), .subcategory(let name, _): MainCategory.icon(for: name)
        case .container: .box
        case .status(let status): status.icon
        case .withVoltage: .bolt
        case .uncertainQuantity: .plusMinus
        case .lowConfidence: .question
        case .defect: .alert
        case .belowMinimum: .belowLine
        case .withoutPicture: .attach
        case .check: .checkCircle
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
        case .lowConfidence: item.confidence == ItemConfidence.low.rawValue
        case .defect: item.isBroken
        case .belowMinimum: item.isBelowMinimum
        case .withoutPicture: item.imageFile.isEmpty
        case .check(let check): PackRuleEngine.holds(check.condition, for: item, image: check.image)
        }
    }
}
