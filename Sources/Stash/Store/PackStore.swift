import Foundation

public struct PackProfile: Equatable, Sendable {
    public var name: String
    public var version: String
    public var roles: [String: SourceRole]
}

public enum PackStore {
    public static let majorityShare = 0.8
    public static let majorityFloor = 3

    public static func load(root: URL = AppPaths.packsDir) -> [PackProfile] {
        packs(root: root).compactMap(\.profile)
    }

    public static let renamedPacks = ["kueche": "kitchenpack"]

    public static func currentID(_ stored: String) -> String {
        renamedPacks[stored.lowercased()] ?? stored
    }

    static func moveRenamed(root: URL) {
        let files = FileManager.default
        for (old, new) in renamedPacks {
            let source = root.appendingPathComponent(old, isDirectory: true)
            let target = root.appendingPathComponent(new, isDirectory: true)
            guard files.fileExists(atPath: source.path), !files.fileExists(atPath: target.path) else { continue }
            try? files.moveItem(at: source, to: target)
        }
    }

    public static func packs(root: URL = AppPaths.packsDir) -> [Pack] {
        moveRenamed(root: root)
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        var seen = Set<String>()
        return folders.sorted { $0.lastPathComponent < $1.lastPathComponent }.compactMap { folder in
            guard let pack = pack(data: try? Data(contentsOf: folder.appendingPathComponent("pack.json")), folder: folder),
                  seen.insert(pack.id.lowercased()).inserted else { return nil }
            return pack
        }
    }

    public static func pack(data: Data?, folder: URL) -> Pack? {
        guard let data, let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        let fallback = folder.lastPathComponent
        let id = currentID(filled(object["name"]) ?? fallback)
        var fields: [String: String] = [:]
        for entry in (object["felder"] as? [[String: Any]]) ?? [] {
            if let column = entry["spalte"] as? String, let role = entry["rolle"] as? String { fields[column] = role }
        }
        let image = fields.filter { $0.value == SourceRole.image.rawValue }.keys.sorted().first
        var checks: [PackCheck] = []
        var unreadable: [String] = []
        var named = Set<String>()
        for (index, entry) in ((object["regeln"] as? [Any]) ?? []).enumerated() {
            let rule = entry as? [String: Any]
            guard (rule?["fuer"] as? String) == "Prüfen" else { continue }
            let name = unique(filled(text(rule?["id"])) ?? String(index + 1), among: &named)
            guard let source = rule?["wenn"] as? String, let condition = PackRuleParser.parse(source) else {
                unreadable.append(name)
                continue
            }
            let text = (rule?["text"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? name
            checks.append(PackCheck(pack: id, rule: name, text: text, condition: condition, image: image))
        }
        var vehicles: [String: String] = [:]
        for (name, path) in (object["vehikel"] as? [String: Any]) ?? [:] {
            if let path = path as? String { vehicles[name] = path }
        }
        let example = (object["auftrag"] as? [String: Any])?["beispiel"] as? [String: Any]
        return Pack(id: id, title: (object["anzeige"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? id,
                    version: text(object["version"]) ?? "", folder: folder,
                    profile: profile(data: data, fallback: fallback).map { PackProfile(name: id, version: $0.version, roles: $0.roles) },
                    fields: fields, checks: checks, unreadable: unreadable,
                    knowledgeFile: object["wissen"] as? String, handoutFile: object["anleitung"] as? String,
                    vehicles: vehicles, orderFormat: text(example?["beipackzettel_format"]) ?? "1", layersFile: filled(object["ebenen"]))
    }

    public static func text(_ value: Any?) -> String? {
        if let string = value as? String { return string }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }

    public static func filled(_ value: Any?) -> String? {
        (value as? String).flatMap { $0.isEmpty ? nil : $0 }
    }

    public static func unique(_ name: String, among taken: inout Set<String>) -> String {
        var candidate = name
        var count = 1
        while !taken.insert(candidate).inserted {
            count += 1
            candidate = name + "-" + String(count)
        }
        return candidate
    }

    public static func profile(data: Data?, fallback: String) -> PackProfile? {
        guard let data, let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        let source = object["quellprofil"] as? [String: Any]
        let columns = (source?["spalten"] as? [String: Any]) ?? source
        guard let columns else { return nil }
        var roles: [String: SourceRole] = [:]
        for (column, value) in columns {
            if let text = value as? String { roles[column] = SourceRole(rawValue: text) }
        }
        guard !roles.isEmpty else { return nil }
        let name = filled(object["name"]) ?? filled(object["pack"]) ?? fallback
        let version = (object["version"] as? String) ?? (object["version"] as? Int).map(String.init) ?? ""
        return PackProfile(name: name, version: version, roles: roles)
    }

    public static func covers(_ profile: PackProfile, _ table: SourceTable) -> Bool {
        let known = table.columns.filter { profile.roles[$0] != nil }.count
        guard known >= majorityFloor, !table.columns.isEmpty else { return false }
        return Double(known) / Double(table.columns.count) >= majorityShare
    }

    public static func apply(_ profile: PackProfile, to suggested: [SourceColumn], table: SourceTable) -> [SourceColumn]? {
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
