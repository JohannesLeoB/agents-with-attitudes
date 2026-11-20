import Observation

@MainActor
@Observable
final class ToolCounts {
    private(set) var counts: [ToolUser: Int] = [:]

    func count(_ groups: [ToolGroup]) {
        var next: [ToolUser: Int] = [:]
        for group in groups {
            guard let user = group.user else { continue }
            next[user, default: 0] += group.tools.count
        }
        if next != counts { counts = next }
    }

    func count(_ user: ToolUser) -> Int { counts[user] ?? 0 }
}
