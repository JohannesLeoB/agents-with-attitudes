import Foundation

struct PackOrder: Codable, Equatable, Sendable {
    let order: String
    let pack: String
    let version: String
    let format: String
    let target: String
    let dataset: String
    let vehicle: String?
    let issued: Date

    enum CodingKeys: String, CodingKey {
        case order = "auftrag"
        case pack
        case version
        case format = "beipackzettel_format"
        case target = "ziel_datensatz"
        case dataset = "datensatz_id"
        case vehicle = "werkzeug"
        case issued = "ausgegeben"
    }

    var values: [(key: String, value: String)] {
        [("auftrag", order), ("pack", pack), ("version", version), ("beipackzettel_format", format),
         ("ziel_datensatz", target), ("werkzeug", vehicle ?? "")]
    }
}
