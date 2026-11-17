import Foundation
import SwiftData

@Model
public final class Relation {
    @Attribute(originalName: "posA") public var positionA: Int
    @Attribute(originalName: "typRaw") public var kindRaw: String
    @Attribute(originalName: "posB") public var positionB: Int
    @Attribute(originalName: "anmerkung") public var note: String

    public init(positionA: Int, kind: RelationType, positionB: Int, note: String = "") {
        self.positionA = positionA
        self.kindRaw = kind.rawValue
        self.positionB = positionB
        self.note = note
    }

    public var kind: RelationType {
        get { RelationType(rawValue: kindRaw) ?? .complements }
        set { kindRaw = newValue.rawValue }
    }
}

public enum RelationType: String, CaseIterable, Identifiable {
    case belongsTo = "gehoert_zu"
    case complements = "ergaenzt"
    case alternative
    case partOfSet = "teil_von_set"
    case replaces = "ersetzt"
    case requiresLimit = "requires_limit"
    case matesWith = "mates_with"
    case drivesLoad = "drives_load"
    case mechanicallyHosts = "mechanically_hosts"

    public var id: String { rawValue }

    public static func parse(_ text: String) -> RelationType? {
        let key = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if key == "alternative_to" { return .alternative }
        return RelationType(rawValue: key)
    }

    public var label: String {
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

    public var reverseLabel: String {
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

    public var symbol: String {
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
