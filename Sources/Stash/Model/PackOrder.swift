import Foundation

public struct PackOrder: Codable, Equatable, Sendable {
    public let order: String
    public let pack: String
    public let version: String
    public let format: String
    public let target: String
    public let dataset: String
    public let vehicle: String?
    public let issued: Date

    public enum CodingKeys: String, CodingKey {
        case order = "auftrag"
        case pack
        case version
        case format = "beipackzettel_format"
        case target = "ziel_datensatz"
        case dataset = "datensatz_id"
        case vehicle = "werkzeug"
        case issued = "ausgegeben"
    }

    public var values: [(key: String, value: String)] {
        [("auftrag", order), ("pack", pack), ("version", version), ("beipackzettel_format", format),
         ("ziel_datensatz", target), ("werkzeug", vehicle ?? "")]
    }
}
