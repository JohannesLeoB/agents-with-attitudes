import Foundation

@MainActor
public enum ItemRoleEngine {
    public static func values(of item: Item) -> [String: String] {
        let mapping = SourceMapping(source: "", table: "", columns: [], pack: nil)
        var values: [String: String] = [:]
        for role in SourceRole.allCases where ![.number, .skip, .extra, .image].contains(role) {
            let value = OriginEngine.text(role, column: "", of: item, mapping: mapping)
            if !value.isEmpty { values[role.rawValue] = value }
        }
        return values
    }
}
