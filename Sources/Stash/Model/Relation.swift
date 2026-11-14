import Foundation
import SwiftData

@Model
final class Relation {
    @Attribute(originalName: "posA") var positionA: Int
    @Attribute(originalName: "typRaw") var kindRaw: String
    @Attribute(originalName: "posB") var positionB: Int
    @Attribute(originalName: "anmerkung") var note: String

    init(positionA: Int, kind: RelationType, positionB: Int, note: String = "") {
        self.positionA = positionA
        self.kindRaw = kind.rawValue
        self.positionB = positionB
        self.note = note
    }

    var kind: RelationType {
        get { RelationType(rawValue: kindRaw) ?? .complements }
        set { kindRaw = newValue.rawValue }
    }
}

enum RelationType: String, CaseIterable, Identifiable {
    case belongsTo = "gehoert_zu"
    case complements = "ergaenzt"
    case alternative
    case partOfSet = "teil_von_set"
    case replaces = "ersetzt"
    case requiresLimit = "requires_limit"
    case matesWith = "mates_with"
    case drivesLoad = "drives_load"
    case mechanicallyHosts = "mechanically_hosts"

    var id: String { rawValue }

    static func parse(_ text: String) -> RelationType? {
        let key = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if key == "alternative_to" { return .alternative }
        return RelationType(rawValue: key)
    }

    var label: String {
        switch self {
        case .belongsTo: "gehört zu"
        case .complements: "ergänzt"
        case .alternative: "ist Alternative zu"
        case .partOfSet: "ist Teil von"
        case .replaces: "ersetzt"
        case .requiresLimit: "braucht Strombegrenzung an"
        case .matesWith: "passt steckbar zu"
        case .drivesLoad: "schaltet"
        case .mechanicallyHosts: "nimmt auf"
        }
    }

    var reverseLabel: String {
        switch self {
        case .belongsTo: "Zubehör"
        case .complements: "wird ergänzt durch"
        case .alternative: "ist Alternative zu"
        case .partOfSet: "enthält"
        case .replaces: "wird ersetzt durch"
        case .requiresLimit: "Quelle mit Strombegrenzung für"
        case .matesWith: "passt steckbar zu"
        case .drivesLoad: "wird geschaltet von"
        case .mechanicallyHosts: "sitzt in"
        }
    }

    var symbol: String {
        switch self {
        case .belongsTo: "link"
        case .complements: "plus.circle"
        case .alternative: "arrow.left.arrow.right"
        case .partOfSet: "shippingbox"
        case .replaces: "arrow.triangle.2.circlepath"
        case .requiresLimit: "bolt"
        case .matesWith: "link"
        case .drivesLoad: "bolt.horizontal"
        case .mechanicallyHosts: "shippingbox"
        }
    }
}
