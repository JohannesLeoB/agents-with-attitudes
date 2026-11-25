import Foundation

public enum SourceRole: String, CaseIterable, Codable, Sendable, Identifiable {
    case title, number, quantity, unit, group, subgroup, place, maker, model, makerNumber, barcode, material, color
    case photoSource, symbol, referenceLink
    case link, datasheet, image, minimum, tags, condition, confidence, counted
    case voltage, current, pitch, width, height, depth, length, electrical, dimensions
    case extra, skip

    public var id: String { rawValue }

    public var key: String { "stash.role." + rawValue }

    public var once: Bool { self != .extra && self != .skip }

    public var group: SourceRoleGroup {
        switch self {
        case .title, .number, .group, .subgroup, .tags: .name
        case .quantity, .unit, .minimum, .counted, .place, .condition, .confidence: .stock
        case .maker, .model, .makerNumber, .barcode: .maker
        case .material, .color: .finish
        case .image, .photoSource, .symbol, .link, .referenceLink, .datasheet: .media
        case .voltage, .current, .electrical: .electrical
        case .pitch, .width, .height, .depth, .length, .dimensions: .measures
        case .extra, .skip: .other
        }
    }
}

public enum SourceRoleGroup: String, CaseIterable, Sendable, Identifiable {
    case name, stock, maker, finish, media, electrical, measures, other

    public var id: String { rawValue }

    public var key: String { "stash.role.group." + rawValue }

    public var roles: [SourceRole] { SourceRole.allCases.filter { $0.group == self } }
}

public enum SourceCertainty: Int, Codable, Sendable, Comparable {
    case guess = 1, likely = 2, sure = 3

    public var key: String {
        switch self {
        case .sure: "settings.profile.certainty.sure"
        case .likely: "settings.profile.certainty.likely"
        case .guess: "settings.profile.certainty.guess"
        }
    }

    public static func < (lhs: SourceCertainty, rhs: SourceCertainty) -> Bool { lhs.rawValue < rhs.rawValue }
}

public struct SourceColumn: Identifiable, Equatable, Codable, Sendable {
    public var name: String
    public var role: SourceRole
    public var certainty: SourceCertainty
    public let samples: [String]
    public var key: String?

    public init(name: String, role: SourceRole, certainty: SourceCertainty, samples: [String], key: String? = nil) {
        self.name = name
        self.role = role
        self.certainty = certainty
        self.samples = samples
        self.key = key
    }

    public var id: String { name }
}

public struct SourceMapping: Equatable, Codable, Sendable {
    public static let enclosed = "Beipackzettel"

    public var source: String
    public var table: String
    public var columns: [SourceColumn]
    public var pack: String?

    public func column(for role: SourceRole) -> String? { columns.first { $0.role == role }?.name }

    public func assigning(_ role: SourceRole, at index: Int) -> SourceMapping {
        guard columns.indices.contains(index) else { return self }
        var next = self
        if role.once, let other = next.columns.firstIndex(where: { $0.role == role }), other != index {
            next.columns[other].role = .extra
        }
        next.columns[index].role = role
        next.columns[index].certainty = .sure
        return next
    }
}
