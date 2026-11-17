import Foundation

public struct ProjectYear: Identifiable, Equatable, Sendable {
    public let year: Int
    public let count: Int

    public var id: Int { year }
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

    public static func filter(_ projects: [Project], query: String, year: Int?) -> [Project] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return projects.filter { project in
            if let year, project.year != year { return false }
            guard !needle.isEmpty else { return true }
            return [project.id, project.name, project.customer, project.code].contains { $0.localizedStandardContains(needle) }
        }
    }

    public static func years(_ projects: [Project]) -> [ProjectYear] {
        var counts: [Int: Int] = [:]
        for project in projects {
            if let year = project.year { counts[year, default: 0] += 1 }
        }
        return counts.keys.sorted(by: >).map { ProjectYear(year: $0, count: counts[$0] ?? 0) }
    }

    public static func nextSerial(year: Int, among projects: [Project]) -> Int {
        (projects.filter { $0.year == year }.compactMap(\.serial).max() ?? 0) + 1
    }
}
