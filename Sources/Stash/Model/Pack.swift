import Foundation

struct Pack: Equatable, Sendable {
    let id: String
    let title: String
    let version: String
    let folder: URL
    let profile: PackProfile?
    let fields: [String: String]
    let checks: [PackCheck]
    let unreadable: [String]
    let knowledgeFile: String?
    let handoutFile: String?
    let vehicles: [String: String]
    let orderFormat: String

    var info: PackInfo {
        PackInfo(id: id, title: title, version: version, fields: fields.count, rules: checks.count, unreadable: unreadable,
                 vehicles: vehicles.keys.sorted(), hasKnowledge: file(knowledgeFile).map { FileManager.default.fileExists(atPath: $0.path) } ?? false,
                 folder: folder)
    }

    func file(_ relative: String?) -> URL? {
        guard let relative, !relative.isEmpty else { return nil }
        let base = folder.standardizedFileURL
        let url = base.appendingPathComponent(relative).standardizedFileURL
        guard url.path.hasPrefix(base.path + "/") else { return nil }
        return url
    }

    func text(_ relative: String?) -> String? {
        guard let url = file(relative), let data = try? Data(contentsOf: url) else { return nil }
        let text = String(decoding: data, as: UTF8.self)
        return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
    }

    func named(_ name: String) -> Bool {
        id.caseInsensitiveCompare(name) == .orderedSame || title.caseInsensitiveCompare(name) == .orderedSame
    }

    func vehicle(named name: String) -> String? {
        vehicles.keys.first { $0.caseInsensitiveCompare(name) == .orderedSame }
    }
}

struct PackCheck: Hashable, Identifiable, Sendable {
    let pack: String
    let rule: String
    let text: String
    let condition: PackRule
    let image: String?

    var id: String { pack + "/" + rule }
}

public struct PackInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let version: String
    public let fields: Int
    public let rules: Int
    public let unreadable: [String]
    public let vehicles: [String]
    public let hasKnowledge: Bool
    public let folder: URL
}

public struct DatasetSource: Equatable, Sendable {
    public let name: String
    public let table: String
    public let columns: Int
    public let pack: String?
    public let read: Date?
}

public struct PackKnowledgeText: Equatable, Sendable {
    public let pack: String
    public let title: String
    public let version: String
    public let text: String
}

public struct PackHandoutText: Equatable, Sendable {
    public let pack: String
    public let title: String
    public let version: String
    public let vehicle: String?
    public let order: String
    public let target: String
    public let text: String
    public let vehicles: [String]
}

public enum PackHandoutResult: Equatable, Sendable {
    case ready(PackHandoutText)
    case noPack(installed: [String])
    case unknownPack(String, installed: [String])
    case unknownVehicle(String, vehicles: [String])
}
