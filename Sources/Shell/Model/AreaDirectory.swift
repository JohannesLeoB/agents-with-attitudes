import Design
import Foundation

struct AreaGroup: Sendable, Decodable, Equatable {
    let id: String
    let areas: [AreaEntry]
}

public struct AreaDirectory: Sendable, Decodable, Equatable {
    let groups: [AreaGroup]

    public init(data: Data) throws {
        self = try JSONDecoder().decode(AreaDirectory.self, from: data)
    }

    init(groups: [AreaGroup]) {
        self.groups = groups
    }

    public var areas: [AreaEntry] { groups.flatMap(\.areas) }

    var first: AreaEntry? { areas.first }

    func area(_ id: String) -> AreaEntry? {
        areas.first { $0.id == id }
    }

    public func entries(kind: String) -> [AreaEntry] {
        areas.filter { $0.kind == kind }
    }

    public func adding(_ records: [AreaRecord]) -> AreaDirectory {
        records.reduce(self) { $0.adding($1) }
    }

    private func adding(_ record: AreaRecord) -> AreaDirectory {
        if area(record.id) != nil {
            return AreaDirectory(groups: groups.map { group in
                AreaGroup(id: group.id, areas: group.areas.map { $0.id == record.id ? $0.titled(record.title) : $0 })
            })
        }
        guard let template = entries(kind: record.kind).first else { return self }
        let entry = AreaEntry(id: record.id, titleKey: template.titleKey, lanes: template.lanes, kind: record.kind, title: record.title)
        return AreaDirectory(groups: groups.map { group in
            guard group.areas.contains(where: { $0.id == template.id }),
                  let last = group.areas.lastIndex(where: { $0.kind == record.kind }) else { return group }
            var areas = group.areas
            areas.insert(entry, at: last + 1)
            return AreaGroup(id: group.id, areas: areas)
        })
    }

    func rows(matching query: String, title: (String) -> String) -> [(group: AreaGroup, areas: [AreaEntry])] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        return groups.compactMap { group in
            let members = group.areas.filter { entry in
                needle.isEmpty || entry.label(title).lowercased().contains(needle)
            }
            return members.isEmpty ? nil : (group, members)
        }
    }

    func menu(matching query: String, title: (String) -> String) -> [AreaMenuLine] {
        var lines: [AreaMenuLine] = []
        var hit = 0
        for row in rows(matching: query, title: title) {
            if !lines.isEmpty { lines.append(.separator(lines.count)) }
            for entry in row.areas {
                lines.append(.entry(entry, hit))
                hit += 1
            }
        }
        return lines
    }
}
