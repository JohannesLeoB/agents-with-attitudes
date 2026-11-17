import Foundation

public struct StockDetail: Sendable, Equatable {
    public let position: Int
    public let name: String
    public let quantity: Int
    public let unit: String
    public let minimum: Int
    public let container: String
    public let category: String
    public let subcategory: String
    public let manufacturer: String
    public let modelType: String
    public let voltageV: Double?
    public let currentA: Double?
    public let electricalNote: String
    public let dimensions: String
    public let pitchMM: Double?
    public let tags: String
    public let extras: [String: String]

    public init(position: Int, name: String, quantity: Int, unit: String, minimum: Int, container: String, category: String,
                subcategory: String, manufacturer: String, modelType: String, voltageV: Double?, currentA: Double?,
                electricalNote: String, dimensions: String, pitchMM: Double?, tags: String, extras: [String: String]) {
        self.position = position
        self.name = name
        self.quantity = quantity
        self.unit = unit
        self.minimum = minimum
        self.container = container
        self.category = category
        self.subcategory = subcategory
        self.manufacturer = manufacturer
        self.modelType = modelType
        self.voltageV = voltageV
        self.currentA = currentA
        self.electricalNote = electricalNote
        self.dimensions = dimensions
        self.pitchMM = pitchMM
        self.tags = tags
        self.extras = extras
    }
}

public struct StockLink: Sendable, Equatable {
    public let kind: String
    public let label: String
    public let position: Int
    public let name: String
    public let note: String
    public let outgoing: Bool

    public init(kind: String, label: String, position: Int, name: String, note: String, outgoing: Bool) {
        self.kind = kind
        self.label = label
        self.position = position
        self.name = name
        self.note = note
        self.outgoing = outgoing
    }
}

public protocol StockDetailPort: Sendable {
    func detail(position: Int) async -> StockDetail?
    func links(of position: Int, kind: String?, limit: Int) async -> [StockLink]
    func place() async -> String?
    func lastRead() async -> String?
}

public extension StockDetailPort {
    func place() async -> String? { nil }
    func lastRead() async -> String? { nil }
}

public protocol StockViewPort: Sendable {
    func show(positions: [Int]) async -> Int
}

public protocol StockActPort: Sendable {
    func perform(_ change: StockChange) async -> StockChangeOutcome
}

public protocol StashStockPort: StockSearchPort, StockDetailPort, StockPlanPort, StockViewPort, StockActPort {}
