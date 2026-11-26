enum SidebarSection: String, CaseIterable {
    case categories
    case filters
    case checks
    case containers
    case baskets
    case projects
    case checkout

    var key: String { "stash.sidebar." + rawValue }
}
