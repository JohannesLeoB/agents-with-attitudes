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

    public static func sorted(_ projects: [Project], by sort: ProjectSort, customOrder: [String] = []) -> [Project] {
        let numbered = sorted(projects)
        let rank = Dictionary(uniqueKeysWithValues: numbered.enumerated().map { ($1.id, $0) })
        func byNumber(_ left: Project, _ right: Project) -> Bool { (rank[left.id] ?? 0) < (rank[right.id] ?? 0) }
        switch sort {
        case .number:
            return numbered
        case .custom:
            let placed = Dictionary(customOrder.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
            return numbered.sorted { left, right in
                switch (placed[left.id], placed[right.id]) {
                case let (l?, r?): return l < r
                case (_?, nil): return true
                case (nil, _?): return false
                default: return byNumber(left, right)
                }
            }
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

    public static func arranged(_ projects: [Project], order: ProjectOrder, customOrder: [String] = []) -> [ProjectGroup] {
        let list = sorted(projects, by: order.sort, customOrder: customOrder)
        guard order.group != .none else { return [ProjectGroup(id: "", label: nil, projects: list)] }
        var groups: [String: [Project]] = [:]
        for project in list { groups[value(project, by: order.group), default: []].append(project) }
        return groups.keys.sorted { left, right in
            if left.isEmpty != right.isEmpty { return !left.isEmpty }
            return left.localizedStandardCompare(right) == .orderedAscending
        }
        .map { ProjectGroup(id: $0, label: $0, projects: groups[$0] ?? []) }
    }

    public static func value(_ project: Project, by group: ProjectGrouping) -> String {
        let raw = switch group {
        case .none: ""
        case .kind: project.facts.kind
        case .phase: project.facts.phase
        case .customer: project.customer
        }
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func facets(_ projects: [Project], known: [String], by group: ProjectGrouping) -> [String] {
        var seen = Set<String>()
        let listed = known.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty && seen.insert($0).inserted }
        let found = projects.filter { !$0.facts.archived }.map { value($0, by: group) }.filter { !$0.isEmpty && seen.insert($0).inserted }
        return listed + found.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    public static func filter(_ projects: [Project], query: String, category: ProjectCategory,
                              needs: [String] = ProjectForm.completeDefault) -> [Project] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return projects.filter { contains($0, category, needs: needs) && matches($0, needle) }
    }

    public static func filter(_ projects: [Project], query: String, facet: String, by group: ProjectGrouping) -> [Project] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return projects.filter { !$0.facts.archived && value($0, by: group) == facet && matches($0, needle) }
    }

    static func matches(_ project: Project, _ needle: String) -> Bool {
        guard !needle.isEmpty else { return true }
        return [project.id, project.name, project.customer, project.code, project.facts.title, project.facts.kind, project.facts.phase]
            .contains { $0.localizedStandardContains(needle) }
    }

    public static func contains(_ project: Project, _ category: ProjectCategory, needs: [String] = ProjectForm.completeDefault) -> Bool {
        let facts = project.facts
        guard project.factsLoaded else { return category == (facts.lead ? .leads : .active) }
        if category == .archived { return facts.archived }
        guard !facts.archived else { return false }
        switch category {
        case .active: return !facts.lead
        case .favorites: return facts.favorite
        case .leads: return facts.lead
        case .incomplete: return incomplete(project, needs: needs)
        case .archived: return false
        }
    }

    public static func incomplete(_ project: Project, needs: [String]) -> Bool {
        needs.contains { required($0, of: project).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    static func required(_ id: String, of project: Project) -> String {
        switch id {
        case "phase": project.facts.phase
        case "kind": project.facts.kind
        case ProjectBuiltinField.customer.rawValue: project.customer
        case ProjectBuiltinField.title.rawValue: project.facts.title
        default: project.facts.fields[id] ?? ""
        }
    }

    public static func nextSerial(year: Int, among projects: [Project]) -> Int {
        (projects.filter { $0.year == year }.compactMap(\.serial).max() ?? 0) + 1
    }
}
