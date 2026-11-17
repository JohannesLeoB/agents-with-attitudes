import Foundation

public enum CabinetMount: String, Codable, Sendable {
    case floor
    case tall
    case wall
}

public enum FrontKind: String, Codable, Sendable {
    case door
    case drawer
    case open
    case appliance
}

public enum CabinetGroup: String, Codable, CaseIterable, Sendable, Identifiable {
    case base
    case tall
    case wall
    case appliance
    case finish

    public var id: String { rawValue }

    public var key: String { "draws.group." + rawValue }

    init(_ mount: CabinetMount) {
        switch mount {
        case .floor: self = .base
        case .tall: self = .tall
        case .wall: self = .wall
        }
    }
}

public struct FrontBand: Hashable, Sendable {
    public let kind: FrontKind
    public let share: Double
}

public struct LibraryCabinet: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let code: String
    public let kind: String
    public let mount: CabinetMount
    public let width: Int?
    public let height: Int?
    public let depth: Int?
    public let fronts: [FrontBand]
    public let appliance: String
    public let library: String
    public let group: CabinetGroup
    public let form: CabinetKind

    public init(id: String, name: String, code: String, kind: String, mount: CabinetMount, width: Int?, height: Int?, depth: Int?,
                fronts: [FrontBand], appliance: String, library: String, group: CabinetGroup? = nil, form: CabinetKind? = nil) {
        self.id = id
        self.name = name
        self.code = CabinetWords.code(code)
        self.kind = kind
        self.mount = mount
        self.width = width
        self.height = height
        self.depth = depth
        self.fronts = fronts
        self.appliance = appliance
        self.library = library
        self.group = group ?? (appliance.isEmpty ? CabinetGroup(mount) : .appliance)
        self.form = form ?? {
            switch mount {
            case .floor: .base
            case .tall: .tall
            case .wall: .wall
            }
        }()
    }
}

public struct CabinetWords: Codable, Equatable, Sendable {
    public var pack: String
    public var columns: [String: String]
    public var mounts: [String: CabinetMount]
    public var fronts: [String: FrontKind]
    public var groups: [String: CabinetGroup]
    public var prefixes: [String: CabinetGroup]

    public init(pack: String = "", columns: [String: String] = [:], mounts: [String: CabinetMount] = [:], fronts: [String: FrontKind] = [:],
                groups: [String: CabinetGroup] = [:], prefixes: [String: CabinetGroup] = [:]) {
        self.pack = pack
        self.columns = columns
        self.mounts = mounts
        self.fronts = fronts
        self.groups = groups
        self.prefixes = prefixes
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        pack = try values.decodeIfPresent(String.self, forKey: .pack) ?? ""
        columns = try values.decodeIfPresent([String: String].self, forKey: .columns) ?? [:]
        mounts = try values.decodeIfPresent([String: CabinetMount].self, forKey: .mounts) ?? [:]
        fronts = try values.decodeIfPresent([String: FrontKind].self, forKey: .fronts) ?? [:]
        groups = try values.decodeIfPresent([String: CabinetGroup].self, forKey: .groups) ?? [:]
        prefixes = try values.decodeIfPresent([String: CabinetGroup].self, forKey: .prefixes) ?? [:]
    }

    public func column(_ role: String) -> String { columns[role] ?? "" }

    public static func code(_ text: String) -> String { text.lowercased().filter(\.isLetter) }

    public func mount(_ kind: String) -> CabinetMount {
        mounts.first { $0.key.lowercased() == kind.trimmingCharacters(in: .whitespaces).lowercased() }?.value ?? .floor
    }

    public func group(kind: String, code: String, appliance: String) -> CabinetGroup {
        let art = kind.trimmingCharacters(in: .whitespaces).lowercased()
        if let named = groups.first(where: { $0.key.lowercased() == art })?.value { return named }
        let letters = Self.code(code)
        if let start = prefixes.filter({ letters.hasPrefix(Self.code($0.key)) && !$0.key.isEmpty }).max(by: { $0.key.count < $1.key.count }) {
            return start.value
        }
        return appliance.trimmingCharacters(in: .whitespaces).isEmpty ? CabinetGroup(mount(kind)) : .appliance
    }

    public func fronts(_ text: String) -> [FrontBand] {
        let parts = text.split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let read: [(FrontKind, Double?)] = parts.compactMap { part in
            let words = part.split(separator: " ").map(String.init)
            guard let word = words.first,
                  let kind = fronts.first(where: { $0.key.lowercased() == word.lowercased() })?.value else { return nil }
            let share = words.dropFirst().compactMap { Double($0.replacingOccurrences(of: ",", with: ".")) }.first
            return (kind, share.flatMap { $0 > 0 ? $0 : nil })
        }
        guard !read.isEmpty else { return [] }
        let given = read.compactMap(\.1).reduce(0, +)
        let missing = read.filter { $0.1 == nil }.count
        let rest = missing > 0 ? max(1 - min(given, 1), 0) / Double(missing) : 0
        let shares = read.map { $0.1 ?? rest }
        let sum = shares.reduce(0, +)
        guard sum > 0 else { return [] }
        return zip(read, shares).map { FrontBand(kind: $0.0.0, share: $0.1 / sum) }
    }
}
