import Foundation

public struct ProjectGroup: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String?
    public let projects: [Project]
}

public enum ProjectListEngine {
    public static func merge(_ lists: [[Project]]) -> [Project] {
        var merged: [String: Project] = [:]
        var order: [String] = []
        for project in lists.joined() {
            if var known = merged[project.id] {
                known.connectors += project.connectors.filter { !known.connectors.contains($0) }
                merged[project.id] = known
            } else {
                merged[project.id] = project
                order.append(project.id)
            }
        }
        return sorted(order.compactMap { merged[$0] })
    }

    public static func sorted(_ projects: [Project]) -> [Project] {
        projects.sorted { left, right in
            switch (left.year, right.year) {
            case let (l?, r?) where l != r: return l > r
            case (nil, _?): return false
            case (_?, nil): return true
            default: break
            }
            switch (left.serial, right.serial) {
            case let (l?, r?) where l != r: return l > r
            default: return left.name.localizedStandardCompare(right.name) == .orderedDescending
            }
        }
    }

    public static func sorted(_ projects: [Project], by sort: ProjectSort) -> [Project] {
        let numbered = sorted(projects)
        let rank = Dictionary(uniqueKeysWithValues: numbered.enumerated().map { ($1.id, $0) })
        func byNumber(_ left: Project, _ right: Project) -> Bool { (rank[left.id] ?? 0) < (rank[right.id] ?? 0) }
        switch sort {
        case .number:
            return numbered
        case .name:
            return projects.sorted { left, right in
                let order = left.title.localizedStandardCompare(right.title)
                return order == .orderedSame ? byNumber(left, right) : order == .orderedAscending
            }
        case .date:
            return projects.sorted { left, right in
                let l = left.modified ?? .distantPast
                let r = right.modified ?? .distantPast
                return l == r ? byNumber(left, right) : l > r
            }
        case .kind:
            return projects.sorted { left, right in
                switch (left.facts.kind.isEmpty, right.facts.kind.isEmpty) {
                case (false, true): return true
                case (true, false): return false
                default:
                    let order = left.facts.kind.localizedStandardCompare(right.facts.kind)
                    return order == .orderedSame ? byNumber(left, right) : order == .orderedAscending
                }
            }
        }
    }

    public static func arranged(_ projects: [Project], order: ProjectOrder) -> [ProjectGroup] {
        let list = sorted(projects, by: order.sort)
        let key: (Project) -> String
        switch order.group {
        case .none: return [ProjectGroup(id: "", label: nil, projects: list)]
        case .kind: key = { $0.facts.kind }
        case .phase: key = { $0.facts.phase }
        case .customer: key = { $0.customer }
        }
        var groups: [String: [Project]] = [:]
        for project in list { groups[key(project).trimmingCharacters(in: .whitespacesAndNewlines), default: []].append(project) }
        return groups.keys.sorted { left, right in
            if left.isEmpty != right.isEmpty { return !left.isEmpty }
            return left.localizedStandardCompare(right) == .orderedAscending
        }
        .map { ProjectGroup(id: $0, label: $0, projects: groups[$0] ?? []) }
    }

    public static func filter(_ projects: [Project], query: String, category: ProjectCategory) -> [Project] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return projects.filter { project in
            guard contains(project, category) else { return false }
            guard !needle.isEmpty else { return true }
            return [project.id, project.name, project.customer, project.code, project.facts.title, project.facts.kind, project.facts.phase]
                .contains { $0.localizedStandardContains(needle) }
        }
    }

    public static func contains(_ project: Project, _ category: ProjectCategory) -> Bool {
        let facts = project.facts
        if category == .archived { return facts.archived }
        guard !facts.archived else { return false }
        switch category {
        case .active: return !facts.lead
        case .favorites: return facts.favorite
        case .leads: return facts.lead
        case .incomplete: return incomplete(project)
        case .archived: return false
        }
    }

    public static func incomplete(_ project: Project) -> Bool {
        [project.facts.phase, project.facts.kind, project.customer].contains { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    public static func counts(_ projects: [Project]) -> [ProjectCategory: Int] {
        var counts: [ProjectCategory: Int] = [:]
        for category in ProjectCategory.allCases {
            counts[category] = projects.filter { contains($0, category) }.count
        }
        return counts
    }

    public static func nextSerial(year: Int, among projects: [Project]) -> Int {
        (projects.filter { $0.year == year }.compactMap(\.serial).max() ?? 0) + 1
    }
}
