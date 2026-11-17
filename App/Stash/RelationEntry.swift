import Stash
import SwiftData

struct RelationEntry: Identifiable {
    let relation: Relation
    let label: String
    let symbol: String
    let other: Item?
    let otherPosition: Int

    var id: PersistentIdentifier { relation.persistentModelID }
}
