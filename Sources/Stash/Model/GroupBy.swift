import Foundation

public enum GroupBy: String, CaseIterable, Identifiable {
    case category = "kategorie"
    case subcategory = "unterkategorie"
    case container
    case manufacturer = "hersteller"
    case status
    case custom = "gruppe"

    public var id: String { rawValue }

    public var key: String {
        switch self {
        case .category: "stash.groupBy.category"
        case .subcategory: "stash.groupBy.subcategory"
        case .container: "stash.groupBy.container"
        case .manufacturer: "stash.groupBy.manufacturer"
        case .status: "stash.groupBy.status"
        case .custom: "stash.groupBy.custom"
        }
    }
}
