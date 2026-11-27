import Foundation

public struct StashItemDetail: Sendable, Equatable {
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
    public let material: String
    public let color: String
    public let deletable: Bool
    public let extras: [String: String]
}

public struct StashLinkLine: Sendable, Equatable {
    public let kind: String
    public let label: String
    public let position: Int
    public let name: String
    public let note: String
    public let outgoing: Bool
}

public enum StashQuery {
    public static func snapshotOutsideFieldTable(position: Int, items: [Item]) -> StashItemDetail? {
        guard let item = items.first(where: { $0.position == position }) else { return nil }
        return StashItemDetail(
            position: item.position, name: item.name, quantity: item.quantity, unit: item.unit, minimum: item.minQuantity,
            container: item.container, category: item.mainCategory, subcategory: item.subcategory,
            manufacturer: item.manufacturer, modelType: item.modelType, voltageV: item.voltageV, currentA: item.currentA,
            electricalNote: item.electricalParameters, dimensions: item.dimensionsNote, pitchMM: item.pitchMM,
            tags: item.tags, material: item.material, color: item.color,
            deletable: item.status.allowsDelete, extras: item.extraFields)
    }

    public static func links(position: Int, kind: String?, items: [Item], relations: [Relation], limit: Int,
                             say: (String) -> String) -> [StashLinkLine] {
        var wanted: RelationType?
        if let kind, !kind.isEmpty {
            guard let parsed = RelationType.parse(kind) else { return [] }
            wanted = parsed
        }
        let names = Dictionary(items.map { ($0.position, $0.name) }, uniquingKeysWith: { first, _ in first })
        var lines: [StashLinkLine] = []
        for relation in relations where relation.positionA == position || relation.positionB == position {
            if let wanted, relation.kind != wanted { continue }
            let outgoing = relation.positionA == position
            let other = outgoing ? relation.positionB : relation.positionA
            lines.append(StashLinkLine(kind: relation.kindRaw, label: say(outgoing ? relation.kind.key : relation.kind.reverseKey),
                                       position: other, name: names[other] ?? "", note: relation.note, outgoing: outgoing))
        }
        lines.sort { ($0.kind, $0.position, $0.outgoing ? 0 : 1) < ($1.kind, $1.position, $1.outgoing ? 0 : 1) }
        return Array(lines.prefix(limit))
    }
}
