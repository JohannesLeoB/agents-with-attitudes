import Foundation

enum ProjectPickEngine {
    enum Pick: Equatable, Sendable {
        case one(ProjectEntry)
        case none
        case many([ProjectEntry])
    }

    static func pick(_ query: String, focused: String?, in entries: [ProjectEntry]) -> Pick {
        let wanted = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if wanted.isEmpty {
            guard let focused, let entry = entries.first(where: { $0.id == focused || $0.projectNumber == focused }) else { return .none }
            return .one(entry)
        }
        let exact = entries.filter {
            $0.id.caseInsensitiveCompare(wanted) == .orderedSame || $0.projectNumber.caseInsensitiveCompare(wanted) == .orderedSame
        }
        if exact.count == 1, let entry = exact.first { return .one(entry) }
        let loose = entries.filter {
            $0.title.localizedCaseInsensitiveContains(wanted) || ($0.customerName?.localizedCaseInsensitiveContains(wanted) ?? false)
        }
        switch loose.count {
        case 0: return .none
        case 1: return .one(loose[0])
        default: return .many(loose)
        }
    }

    static func failure(_ pick: Pick, query: String) -> ToolResult? {
        switch pick {
        case .one: nil
        case .none: .failure("assistant.projects.noMatch", query)
        case .many(let entries):
            .failure("assistant.change.manyProjects", query, entries.prefix(ListingEngine.rowLimit).map(label).joined(separator: ", "))
        }
    }

    static func label(_ entry: ProjectEntry) -> String {
        entry.projectNumber.isEmpty ? entry.title : "\(entry.projectNumber) \(entry.title)"
    }
}
