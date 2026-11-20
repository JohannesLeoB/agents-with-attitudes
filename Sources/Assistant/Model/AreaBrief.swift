import Foundation

public struct AreaBrief: Sendable, Equatable {
    public let role: String
    public let name: String
    public let kits: Set<ToolKit>
    public let focus: String
    public let details: [String]

    public static let projectKits: Set<ToolKit> = [.notes, .mail, .calendar, .contacts, .files, .projects, .time, .estimate, .draws, .workbench]
    public static let stashKits: Set<ToolKit> = [.notes, .stock, .workbench]

    public init(role: String, name: String = "", kits: Set<ToolKit>, focus: String = "", details: [String] = []) {
        self.role = role
        self.name = name
        self.kits = kits
        self.focus = focus
        self.details = details
    }
}
