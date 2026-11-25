import Foundation

@MainActor
public enum OriginEngine {
    public static func iso(_ date: Date) -> String { date.formatted(.iso8601) }

    public static func date(_ text: String) -> Date? { try? Date(text, strategy: .iso8601) }

    public static func decode(_ json: String) -> ItemOrigin? {
        guard !json.isEmpty, let data = json.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(ItemOrigin.self, from: data)
    }

    public static func encode(_ origin: some Encodable) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(origin) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    public static func stamp(_ stamp: OriginStamp, key: String, row: [String: String], mapping: SourceMapping,
                      previous: ItemOrigin?, kept: Set<String> = []) -> ItemOrigin {
        let at = iso(stamp.at)
        var values: [String: String] = [:]
        var since: [String: String] = [:]
        for column in mapping.columns where column.role != .skip {
            guard let value = row[column.name] else { continue }
            values[column.name] = value
            if let previous, previous.values[column.name] == value, let earlier = previous.since[column.name] {
                since[column.name] = earlier
            } else {
                since[column.name] = at
            }
        }
        return ItemOrigin(src: stamp.src, rec: key.isEmpty ? nil : key, at: at, values: values, since: since,
                          kept: kept.isEmpty ? nil : kept.sorted())
    }

    public static func taken(in json: String) -> [String: TakenValue] {
        guard !json.isEmpty, let data = json.data(using: .utf8) else { return [:] }
        return (try? JSONDecoder().decode(TakenOrigin.self, from: data))?.taken ?? [:]
    }

    public static func take(_ keys: some Sequence<String>, from source: String, into item: Item, at date: Date = Date()) {
        var taken = taken(in: item.originJSON)
        for key in keys {
            guard let value = StashFieldEngine.read(key, of: item) else { continue }
            taken[StashFieldEngine.roles[key]?.rawValue ?? key] = TakenValue(url: source, at: iso(date), value: value)
        }
        if var origin = decode(item.originJSON) {
            origin.taken = taken
            item.originJSON = encode(origin)
        } else {
            item.originJSON = encode(TakenOrigin(taken: taken))
        }
    }

    public static func takenOrigins(of item: Item) -> [SourceRole: ValueOrigin] {
        var result: [SourceRole: ValueOrigin] = [:]
        for (key, entry) in taken(in: item.originJSON) {
            guard let role = SourceRole(rawValue: key), let field = StashFieldEngine.roles.first(where: { $0.value == role })?.key else { continue }
            result[role] = ValueOrigin(source: entry.url, field: role.rawValue, since: date(entry.at),
                                       locallyChanged: StashFieldEngine.read(field, of: item) != entry.value, link: entry.url)
        }
        return result
    }

    public static func renamed(_ origin: ItemOrigin, _ renamed: [SyncPlan.ColumnRename]) -> ItemOrigin {
        var moved = origin
        moved.values = SyncPlanEngine.renamedValues(origin.values, renamed)
        moved.since = SyncPlanEngine.renamedValues(origin.since, renamed)
        if let kept = origin.kept { moved.kept = SyncPlanEngine.renamedColumns(Set(kept), renamed).sorted() }
        return moved
    }

    public static func probe(_ row: [String: String], mapping: SourceMapping, position: Int) -> Item {
        let item = Item(position: position)
        item.status = .active
        item.clearDefaults()
        SourceImportStore.fill(item, row: row, mapping: mapping)
        if let column = mapping.column(for: .image), let value = row[column], !value.isEmpty {
            let names = SourceImportStore.fileNames(value)
            item.imageFile = names.first ?? ""
            item.extraImageList = Array(names.dropFirst())
        }
        return item
    }

    public static func compared(_ mapping: SourceMapping) -> [SourceColumn] {
        mapping.columns.filter { $0.role != .skip && $0.role != .number }
    }

    public static func text(_ role: SourceRole, column: String, of item: Item, mapping: SourceMapping) -> String {
        let base: String
        switch role {
        case .number, .skip: return ""
        case .extra: return item.extraFields[column] ?? ""
        case .title: base = item.name
        case .quantity:
            let marked = mapping.column(for: .counted) == nil && item.quantityConfirmed.hasPrefix("Nein (")
            base = String(item.quantity) + (marked ? " " + item.quantityConfirmed : "")
        case .unit: base = item.unit
        case .group: base = item.mainCategory
        case .subgroup: base = item.subcategory
        case .place: base = item.container
        case .maker: base = item.manufacturer
        case .model: base = item.modelType
        case .makerNumber: base = item.manufacturerNumber
        case .barcode: base = item.ean
        case .material: base = item.material
        case .color: base = item.color
        case .link: base = item.productLink
        case .datasheet: base = item.datasheetLink
        case .image:
            let stored = ([item.imageFile] + item.extraImageList).filter { !$0.isEmpty }
            if let raw = item.extraFields[column] {
                let named = SourceImportStore.fileNames(raw)
                if Set(stored).isSubset(of: named) { return named.joined(separator: "|") }
            }
            base = stored.joined(separator: "|")
        case .photoSource: base = item.photoSource
        case .symbol: base = item.sfSymbol
        case .referenceLink: base = item.referenceLink
        case .minimum: base = String(item.minQuantity)
        case .tags: base = item.tags
        case .condition: base = item.condition
        case .confidence: base = item.confidence
        case .counted: base = item.quantityConfirmed
        case .voltage: base = NumberText.format(item.voltageV)
        case .current: base = NumberText.format(item.currentA)
        case .pitch: base = NumberText.format(item.pitchMM)
        case .width: base = NumberText.format(item.widthMM)
        case .height: base = NumberText.format(item.heightMM)
        case .depth: base = NumberText.format(item.depthMM)
        case .length: base = NumberText.format(item.lengthMM)
        case .electrical: base = item.electricalParameters
        case .dimensions: base = item.dimensionsNote
        }
        guard let extra = item.extraFields[column] else { return base }
        return base.isEmpty ? extra : base + " \u{00B7} " + extra
    }

    public static func adopt(_ role: SourceRole, column: String, from probe: Item, into item: Item, mapping: SourceMapping) {
        switch role {
        case .number, .skip, .extra: break
        case .title: item.name = probe.name
        case .quantity:
            item.quantity = probe.quantity
            if mapping.column(for: .counted) == nil, probe.quantityConfirmed.hasPrefix("Nein (") || item.quantityConfirmed.hasPrefix("Nein (") {
                item.quantityConfirmed = probe.quantityConfirmed
            }
        case .unit: item.unit = probe.unit
        case .group: item.mainCategory = probe.mainCategory
        case .subgroup: item.subcategory = probe.subcategory
        case .place: item.container = probe.container
        case .maker: item.manufacturer = probe.manufacturer
        case .model: item.modelType = probe.modelType
        case .makerNumber: item.manufacturerNumber = probe.manufacturerNumber
        case .barcode: item.ean = probe.ean
        case .material: item.material = probe.material
        case .color: item.color = probe.color
        case .link: item.productLink = probe.productLink
        case .datasheet: item.datasheetLink = probe.datasheetLink
        case .image:
            item.imageFile = probe.imageFile
            item.extraImages = probe.extraImages
        case .photoSource: item.photoSource = probe.photoSource
        case .symbol: item.sfSymbol = probe.sfSymbol
        case .referenceLink: item.referenceLink = probe.referenceLink
        case .minimum: item.minQuantity = probe.minQuantity
        case .tags: item.tags = probe.tags
        case .condition: item.condition = probe.condition
        case .confidence: item.confidence = probe.confidence
        case .counted: item.quantityConfirmed = probe.quantityConfirmed
        case .voltage: item.voltageV = probe.voltageV
        case .current: item.currentA = probe.currentA
        case .pitch: item.pitchMM = probe.pitchMM
        case .width: item.widthMM = probe.widthMM
        case .height: item.heightMM = probe.heightMM
        case .depth: item.depthMM = probe.depthMM
        case .length: item.lengthMM = probe.lengthMM
        case .electrical: item.electricalParameters = probe.electricalParameters
        case .dimensions: item.dimensionsNote = probe.dimensionsNote
        }
        var fields = item.extraFields
        if let value = probe.extraFields[column] { fields[column] = value } else { fields.removeValue(forKey: column) }
        if fields != item.extraFields { item.extraFields = fields }
    }

    public static func changedLocally(_ item: Item, mapping: SourceMapping) -> Set<String> {
        guard let origin = decode(item.originJSON), !origin.values.isEmpty else { return [] }
        let last = probe(origin.values, mapping: mapping, position: item.position)
        var changed = Set<String>()
        for column in compared(mapping) where origin.values[column.name] != nil || item.extraFields[column.name] != nil {
            if text(column.role, column: column.name, of: item, mapping: mapping) != text(column.role, column: column.name, of: last, mapping: mapping) {
                changed.insert(column.name)
            }
        }
        return changed
    }

    public static func title(_ src: String) -> Phrase {
        if src.hasPrefix("datei/") { return Phrase("stash.origin.file", String(src.dropFirst(6))) }
        let kind = src.split(separator: "/").first.map(String.init) ?? src
        return .plain(kind.prefix(1).uppercased() + kind.dropFirst())
    }

    public static func origins(of item: Item, mapping: SourceMapping?, source: String) -> [String: ValueOrigin] {
        guard let origin = decode(item.originJSON) else { return [:] }
        let shown = source
        let changed = mapping.map { changedLocally(item, mapping: $0) } ?? []
        var result: [String: ValueOrigin] = [:]
        for column in origin.values.keys {
            result[column] = ValueOrigin(source: shown, field: column, since: origin.since[column].flatMap(date),
                                         locallyChanged: changed.contains(column))
        }
        return result
    }
}
