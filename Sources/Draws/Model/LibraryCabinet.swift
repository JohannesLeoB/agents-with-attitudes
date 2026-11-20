import Foundation

public struct FrontBand: Hashable, Sendable {
    public let kind: FrontType
    public let share: Double
}

public struct LibraryCabinet: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let code: String
    public let groupName: String
    public let mount: CabinetMount
    public let width: Int?
    public let height: Int?
    public let depth: Int?
    public let fronts: [FrontBand]
    public let appliance: String
    public let library: String
    public let group: CabinetGroup
    public let kind: CabinetKind

    public init(id: String, name: String, code: String, groupName: String, mount: CabinetMount, width: Int?, height: Int?, depth: Int?,
                fronts: [FrontBand], appliance: String, library: String, group: CabinetGroup? = nil, kind: CabinetKind? = nil) {
        self.id = id
        self.name = name
        self.code = CabinetWords.code(code)
        self.groupName = groupName
        self.mount = mount
        self.width = width
        self.height = height
        self.depth = depth
        self.fronts = fronts
        self.appliance = appliance
        self.library = library
        self.group = group ?? (appliance.isEmpty ? CabinetGroup(mount) : .appliance)
        self.kind = kind ?? {
            switch mount {
            case .floor: .base
            case .tall: .tall
            case .wall: .wall
            case .stack: .top
            }
        }()
    }
}
