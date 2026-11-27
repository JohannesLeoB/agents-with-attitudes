import Foundation

public struct ProjectBoardColumn: Sendable {
    public let phase: String
    public let projects: [Project]
}

public enum ProjectBoardEngine {
    public static func columns(_ projects: [Project], phases: [String]) -> [ProjectBoardColumn] {
        let found = projects.map(\.facts.phase).filter { !$0.isEmpty && !phases.contains($0) }
        let order = (phases + found).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        let columns = order.map { phase in ProjectBoardColumn(phase: phase, projects: projects.filter { $0.facts.phase == phase }) }
        let without = projects.filter { $0.facts.phase.isEmpty }
        return (without.isEmpty ? [] : [ProjectBoardColumn(phase: "", projects: without)]) + columns
    }
}
