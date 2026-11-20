import Foundation
import Shell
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

    public var key: String { "stash.relation." + rawValue }

    public var reverseKey: String { "stash.relation.reverse." + rawValue }

    public var icon: Icon {
        switch self {
        case .belongsTo, .matesWith: .link
        case .complements: .plus
        case .alternative: .swap
        case .partOfSet, .mechanicallyHosts: .box
        case .replaces: .sync
        case .requiresLimit, .drivesLoad: .bolt
        }
    }
}
