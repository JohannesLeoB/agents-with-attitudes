import Foundation
import Project

public enum PlanEngine {
    public static let pointsPerMillimetre = 72.0 / 25.4
    public static let zoneRows = 4.0
    static let fileDateFormat = "yyMMdd"
    static let fileDateToken = "jjmmtt"
    static let fileExtension = "pdf"
    static let joiner = "_"
    static let unsafe: Set<Character> = ["/", ":", "\\", "\n", "\r", "\t"]

    public static func facts(project: Project?, letter: String, stage: String, scale: String, format: String, date: String) -> [String: String] {
        var facts: [String: String] = [:]
        for (key, value) in project?.facts.fields ?? [:] { facts[key.lowercased()] = value }
        let number = project?.number ?? ""
        let title = project?.title ?? ""
        let known = [
            "nummer": number, "kunde": project?.customer ?? "", "titel": title, "projekt": number.isEmpty ? title : number,
            "datum": date, "massstab": scale, "format": format, "stufe": stage, "variante": letter,
        ]
        for (key, value) in known where !value.isEmpty { facts[key] = value }
        return facts
    }

    public static func value(_ field: TitleField, facts: [String: String]) -> String {
        field.text.isEmpty ? facts[field.source.lowercased()] ?? "" : field.text
    }

    public static func scaleLabel(_ scale: Int?) -> String {
        scale.map { "1:" + String($0) } ?? ""
    }

    public static func date(_ date: Date, format: String) -> String {
        guard !format.isEmpty else { return "" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    public static func fileName(_ pattern: String, facts: [String: String], date: Date) -> String {
        var name = ""
        var rest = Substring(pattern)
        while let open = rest.firstIndex(of: "<"), let close = rest[open...].firstIndex(of: ">") {
            name += rest[..<open]
            let token = rest[rest.index(after: open)..<close].lowercased()
            name += token == fileDateToken ? Self.date(date, format: fileDateFormat) : facts[token] ?? ""
            rest = rest[rest.index(after: close)...]
        }
        name += rest
        name = String(name.map { unsafe.contains($0) ? "-" : $0 })
        while name.contains(joiner + joiner) { name = name.replacingOccurrences(of: joiner + joiner, with: joiner) }
        name = name.replacingOccurrences(of: joiner + ".", with: ".")
        while name.hasPrefix(joiner) { name.removeFirst() }
        if (name as NSString).pathExtension.lowercased() != fileExtension { name += "." + fileExtension }
        return name
    }

    public static func scale(_ variant: Variant, setup: DrawingSetup, library: [Cabinet] = []) -> Int? {
        let sheet = setup.sheet
        guard sheet.drawable else { return nil }
        let drawn = variant.zones.filter { !$0.parsed.isEmpty }
        let height = Double(setup.elevation.height)
        let rows = drawn.map { zone in
            let scene = SceneEngine.drawing(zone, setup: setup, library: library)
            return (width: Double(zone.total) + (scene?.width ?? 0), height: max(height, scene?.height ?? 0), gap: scene == nil ? 0.0 : 1.0)
        }
        return sheet.scales.filter { $0 > 0 }.sorted().first { scale in
            let size = Double(scale)
            return rows.allSatisfy { $0.width / size + $0.gap * sheet.gap <= sheet.drawingWidth }
                && rows.reduce(0) { $0 + $1.height / size + sheet.gap * zoneRows } <= sheet.drawingHeight
        }
    }

    public static func changes(from base: Variant, to variant: Variant) -> [Int: ZoneChange] {
        var found: [Int: ZoneChange] = [:]
        for index in 0..<max(base.zones.count, variant.zones.count) {
            let zone = variant.zones.indices.contains(index) ? variant.zones[index] : nil
            let other = base.zones.indices.contains(index) ? base.zones[index] : nil
            let ours = zone?.parsed ?? []
            let theirs = other?.parsed ?? []
            var change = ZoneChange(removed: max(0, theirs.count - ours.count), dropped: zone == nil && !theirs.isEmpty)
            if let zone {
                for (position, segment) in ours.enumerated()
                where !theirs.indices.contains(position) || theirs[position] != segment
                    || zone.compartments(at: position) != (other?.compartments(at: position) ?? []) {
                    change.segments.insert(position)
                }
            }
            if !change.isEmpty { found[index] = change }
        }
        return found
    }

    public static func inventory(_ variant: Variant) -> PlanInventory {
        var inventory = PlanInventory()
        for zone in variant.zones {
            for (index, segment) in zone.parsed.enumerated() {
                switch segment.kind {
                case .sink: inventory.sinks += 1
                case .dishwasher: inventory.dishwashers += 1
                case .plain, .door, .drawers: break
                }
                if segment.kind != .dishwasher { inventory.carcasses += 1 }
                let fits = zone.compartments(at: index)
                if fits.isEmpty, segment.kind == .drawers { inventory.drawers += segment.count }
                for fit in fits {
                    switch fit.kind {
                    case .drawer: inventory.drawers += fit.count
                    case .open: inventory.open += 1
                    case .shelves: inventory.shelves += fit.count
                    case .appliance: inventory.appliances += 1
                    }
                }
            }
        }
        return inventory
    }
}
