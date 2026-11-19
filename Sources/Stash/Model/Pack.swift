import Foundation

public struct Pack: Equatable, Sendable {
    public let id: String
    public let title: String
    public let version: String
    public let folder: URL
    public let profile: PackProfile?
    public let fields: [String: String]
    public let checks: [PackCheck]
    public let unreadable: [String]
    public let knowledgeFile: String?
    public let handoutFile: String?
    public let vehicles: [String: String]
    public let orderFormat: String
    public let layersFile: String?

    public var info: PackInfo {
        PackInfo(id: id, title: title, version: version, fields: fields.count, rules: checks.count, unreadable: unreadable,
                 vehicles: usableVehicles, folder: folder)
    }

    public var usableVehicles: [String] {
        vehicles.keys.sorted().filter { text(vehicles[$0]) != nil }
    }

    public func file(_ relative: String?) -> URL? {
        guard let relative, !relative.isEmpty, let base = Self.real(folder),
              let real = Self.real(folder.appendingPathComponent(relative)), real.hasPrefix(base + "/") else { return nil }
        return URL(fileURLWithPath: real)
    }

    public static func real(_ url: URL) -> String? {
        guard let resolved = realpath(url.path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    public func text(_ relative: String?) -> String? {
        guard let url = file(relative), let data = try? Data(contentsOf: url) else { return nil }
        let text = String(decoding: data, as: UTF8.self)
        return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
    }

    public func layers() -> [Data] {
        guard let root = file(layersFile) else { return [] }
        var folder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: root.path, isDirectory: &folder), folder.boolValue else {
            return (try? Data(contentsOf: root)).map { [$0] } ?? []
        }
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []).filter { $0.hasSuffix(".json") }.sorted()
        return names.compactMap { name in file((layersFile ?? "") + "/" + name).flatMap { try? Data(contentsOf: $0) } }
    }

    public func named(_ name: String) -> Bool {
        id.caseInsensitiveCompare(PackStore.currentID(name)) == .orderedSame || title.caseInsensitiveCompare(name) == .orderedSame
    }

    public func vehicle(named name: String) -> String? {
        vehicles.keys.first { $0.caseInsensitiveCompare(name) == .orderedSame }
    }
}

public struct PackCheck: Hashable, Identifiable, Sendable {
    public let pack: String
    public let rule: String
    public let text: String
    public let condition: PackRule
    public let image: String?

    public var id: String { pack + "/" + rule }

    public func reading(image column: String?) -> PackCheck {
        guard let column, column != image else { return self }
        return PackCheck(pack: pack, rule: rule, text: text, condition: condition, image: column)
    }
}

public struct PackInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let version: String
    public let fields: Int
    public let rules: Int
    public let unreadable: [String]
    public let vehicles: [String]
    public let folder: URL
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
    case unrecorded(String)
}
