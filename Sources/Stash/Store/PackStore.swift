import Foundation

public struct PackProfile: Equatable, Sendable {
    public var name: String
    public var version: String
    public var roles: [String: SourceRole]
}

enum PackStore {
    static let majorityShare = 0.8
    static let majorityFloor = 3

    static func load(root: URL = AppPaths.packsDir) -> [PackProfile] {
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        return folders.sorted { $0.lastPathComponent < $1.lastPathComponent }.compactMap { folder in
            profile(data: try? Data(contentsOf: folder.appendingPathComponent("pack.json")), fallback: folder.lastPathComponent)
        }
    }

    static func profile(data: Data?, fallback: String) -> PackProfile? {
        guard let data, let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        let source = object["quellprofil"] as? [String: Any]
        let columns = (source?["spalten"] as? [String: Any]) ?? source
        guard let columns else { return nil }
        var roles: [String: SourceRole] = [:]
        for (column, value) in columns {
            if let text = value as? String { roles[column] = SourceRole(rawValue: text) }
        }
        guard !roles.isEmpty else { return nil }
        let name = (object["name"] as? String) ?? (object["pack"] as? String) ?? fallback
        let version = (object["version"] as? String) ?? (object["version"] as? Int).map(String.init) ?? ""
        return PackProfile(name: name, version: version, roles: roles)
    }

    static func covers(_ profile: PackProfile, _ table: SourceTable) -> Bool {
        let known = table.columns.filter { profile.roles[$0] != nil }.count
        guard known >= majorityFloor, !table.columns.isEmpty else { return false }
        return Double(known) / Double(table.columns.count) >= majorityShare
    }

    static func apply(_ profile: PackProfile, to suggested: [SourceColumn], table: SourceTable) -> [SourceColumn]? {
        guard covers(profile, table) else { return nil }
        var columns = suggested
        var taken = Set<SourceRole>()
        for index in columns.indices {
            guard let role = profile.roles[columns[index].name] else { continue }
            let own = role == .extra && columns[index].role != .extra && columns[index].certainty == .sure
            if own { continue }
            if role.once, taken.contains(role) { continue }
            columns[index].role = role
            columns[index].certainty = .sure
            if role.once { taken.insert(role) }
        }
        for index in columns.indices {
            let role = columns[index].role
            guard role.once else { continue }
            let fromPack = profile.roles[columns[index].name] != nil && columns[index].certainty == .sure
            if fromPack { continue }
            if taken.contains(role) {
                columns[index].role = .extra
                columns[index].certainty = .guess
            } else {
                taken.insert(role)
            }
        }
        return columns
    }
}
