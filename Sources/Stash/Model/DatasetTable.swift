import Foundation

public enum DatasetTable: String, CaseIterable, Sendable {
    case items
    case relations
    case stock
    case attachments
    case parts
    case baskets
    case basketLines = "basket_lines"
    case checkouts
    case checkoutLines = "checkout_lines"
    case projects
    case projectLines = "project_lines"

    public var keyColumns: [String] {
        switch self {
        case .items: ["Pos"]
        case .relations: ["pos_a", "kind", "pos_b"]
        case .stock: ["pos", "date", "who", "text", "delta", "after", "undo"]
        case .attachments: ["pos", "file"]
        case .parts: ["parent", "child"]
        case .baskets, .checkouts, .projects: ["uid"]
        case .basketLines: ["basket", "pos"]
        case .checkoutLines: ["checkout", "pos", "name"]
        case .projectLines: ["project", "pos", "assembly"]
        }
    }

    public func key(of row: [String: String]) -> String {
        keyColumns.map { row[$0] ?? "" }.joined(separator: "|")
    }
}
