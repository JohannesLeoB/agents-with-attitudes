import Foundation

public struct CabinetWords: Decodable, Equatable, Sendable {
    public var pack: String
    public var columns: [String: String]
    public var mounts: [String: CabinetMount]
    public var fronts: [String: FrontType]
    public var groups: [String: CabinetGroup]
    public var prefixes: [String: CabinetGroup]

    public init(pack: String = "", columns: [String: String] = [:], mounts: [String: CabinetMount] = [:], fronts: [String: FrontType] = [:],
                groups: [String: CabinetGroup] = [:], prefixes: [String: CabinetGroup] = [:]) {
        self.pack = pack
        self.columns = columns
        self.mounts = mounts
        self.fronts = fronts
        self.groups = groups
        self.prefixes = prefixes
    }

    enum CodingKeys: String, CodingKey {
        case pack, columns, mounts, fronts, groups, prefixes
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        pack = try values.decodeIfPresent(String.self, forKey: .pack) ?? ""
        columns = try values.decodeIfPresent([String: String].self, forKey: .columns) ?? [:]
        mounts = try values.decodeIfPresent([String: CabinetMount].self, forKey: .mounts) ?? [:]
        fronts = try (values.decodeIfPresent([String: String].self, forKey: .fronts) ?? [:]).compactMapValues(FrontType.init(setupWord:))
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
        let read: [(FrontType, Double?)] = parts.compactMap { part in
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
