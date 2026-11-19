import Foundation

public struct StockReorder: Sendable, Equatable {
    public let position: Int
    public let name: String
    public let unit: String
    public let quantity: Int
    public let minimum: Int
    public let target: Int
    public let suggested: Int
    public let projectShortage: Int
    public let reason: String
    public let link: String

    public init(position: Int, name: String, unit: String, quantity: Int, minimum: Int, target: Int, suggested: Int,
                projectShortage: Int, reason: String, link: String) {
        self.position = position
        self.name = name
        self.unit = unit
        self.quantity = quantity
        self.minimum = minimum
        self.target = target
        self.suggested = suggested
        self.projectShortage = projectShortage
        self.reason = reason
        self.link = link
    }
}

public struct StockProject: Sendable, Equatable {
    public let name: String
    public let number: String
    public let status: String
    public let lines: Int
    public let shortages: Int

    public init(name: String, number: String, status: String, lines: Int, shortages: Int) {
        self.name = name
        self.number = number
        self.status = status
        self.lines = lines
        self.shortages = shortages
    }
}

public struct StockNeedsEntry: Sendable, Equatable {
    public let position: Int
    public let name: String
    public let unit: String
    public let assembly: Int
    public let state: String
    public let needed: Int
    public let free: Int
    public let shortage: Int

    public init(position: Int, name: String, unit: String, assembly: Int, state: String, needed: Int, free: Int, shortage: Int) {
        self.position = position
        self.name = name
        self.unit = unit
        self.assembly = assembly
        self.state = state
        self.needed = needed
        self.free = free
        self.shortage = shortage
    }
}

public enum StockNeeds: Sendable, Equatable {
    case notFound
    case ambiguous([String])
    case found(title: String, status: String, entries: [StockNeedsEntry], file: String)
}

public protocol StockNeedsPort: Sendable {
    func reorder(limit: Int) async -> [StockReorder]
    func reorderFile() async -> String
    func projects() async -> [StockProject]
    func needs(project: String) async -> StockNeeds
}
