import Foundation

public struct AreaBrief: Sendable, Equatable {
    public let role: String
    public let name: String
    public let kits: Set<ToolKit>

    public init(role: String, name: String = "", kits: Set<ToolKit>) {
        self.role = role
        self.name = name
        self.kits = kits
    }
}
