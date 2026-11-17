import Foundation

public enum GroupBy: String, CaseIterable, Identifiable {
    case category = "kategorie"
    case subcategory = "unterkategorie"
    case container
    case manufacturer = "hersteller"
    case status
    case custom = "gruppe"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .category: "Kategorie"
        case .subcategory: "Unterkategorie"
        case .container: "Container"
        case .manufacturer: "Hersteller"
        case .status: "Status"
        case .custom: "Gruppe"
        }
    }
}
