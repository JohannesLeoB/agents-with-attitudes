import Foundation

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
        case .wall, .stack: self = .wall
        }
    }
}
