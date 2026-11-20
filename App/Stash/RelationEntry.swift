import Stash
import Shell
import SwiftData

struct RelationEntry: Identifiable {
    let relation: Relation
    let label: String
    let icon: Icon
    let other: Item?
    let otherPosition: Int

    var id: PersistentIdentifier { relation.persistentModelID }
}
