import Foundation

enum SearchEngine {
    static func splitTokens(_ query: String) -> [String] {
        query.split(separator: " ").map(String.init)
    }

    static func matches(_ item: Item, tokens: [String]) -> Bool {
        tokens.allSatisfy { token in item.searchHaystack.localizedStandardContains(token) }
    }

    static func visibleItems(_ items: [Item], filter: SidebarFilter, query: String, sort: SortOption) -> [Item] {
        let tokens = splitTokens(query)
        return items
            .filter { filter.matches($0) && matches($0, tokens: tokens) }
            .sorted { sort.areInIncreasingOrder($0, $1) }
    }
}
