import Foundation

public struct RecognizedItem: Sendable, Equatable {
    public var name: String?
    public var manufacturer: String?
    public var modelType: String?
    public var manufacturerNumber: String?
    public var ean: String?
    public var category: String?
    public var subcategory: String?
    public var voltageV: Double?
    public var currentA: Double?
    public var dimensions: String?
    public var electricalNote: String?
    public var tags: String?

    public init(name: String? = nil, manufacturer: String? = nil, modelType: String? = nil, manufacturerNumber: String? = nil,
                ean: String? = nil, category: String? = nil, subcategory: String? = nil, voltageV: Double? = nil,
                currentA: Double? = nil, dimensions: String? = nil, electricalNote: String? = nil, tags: String? = nil) {
        self.name = name
        self.manufacturer = manufacturer
        self.modelType = modelType
        self.manufacturerNumber = manufacturerNumber
        self.ean = ean
        self.category = category
        self.subcategory = subcategory
        self.voltageV = voltageV
        self.currentA = currentA
        self.dimensions = dimensions
        self.electricalNote = electricalNote
        self.tags = tags
    }
}

public typealias ItemRecognizer = @Sendable (_ image: URL, _ code: String?, _ categories: [String]) async throws -> RecognizedItem

extension Item {
    public func apply(_ guess: RecognizedItem, code: String?) {
        if let value = guess.name { name = value }
        if let value = guess.manufacturer { manufacturer = value }
        if let value = guess.modelType { modelType = value }
        if let value = guess.manufacturerNumber { manufacturerNumber = value }
        if let value = guess.ean { ean = value }
        if let value = guess.category, MainCategory(rawValue: value) != nil { mainCategory = value }
        if let value = guess.subcategory { subcategory = value }
        if let value = guess.voltageV, value > 0 { voltageV = value }
        if let value = guess.currentA, value > 0 { currentA = value }
        if let value = guess.dimensions { dimensionsNote = value }
        if let value = guess.electricalNote { electricalParameters = value }
        if let value = guess.tags { tags = value }
        confidence = "niedrig"
        if let code = code?.trimmingCharacters(in: .whitespacesAndNewlines), !code.isEmpty {
            switch ScanResolver.field(for: code) {
            case .ean: if ean.isEmpty { ean = code }
            case .manufacturerNumber: if manufacturerNumber.isEmpty { manufacturerNumber = code }
            }
        }
    }
}
