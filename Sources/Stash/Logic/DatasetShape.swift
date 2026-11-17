import Foundation

public enum DatasetShape {
    public static let ungrouped = "Ohne Gruppe"

    public static let placeholders: Set<String> = ["n/a", "na", "n.a.", "n. a.", "k.a.", "k. a.", "-", "\u{2013}", "\u{2014}", "?", "none", "null"]

    public static func blank(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || placeholders.contains(trimmed.lowercased())
    }

    public static func groups(of items: [Item]) -> [String] {
        Set(items.map(\.mainCategory)).filter { !$0.isEmpty }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    public static func hasUngrouped(_ items: [Item]) -> Bool { items.contains { $0.mainCategory.isEmpty } }

    public static func hasElectrical(_ items: [Item]) -> Bool { items.contains(where: \.hasElectrical) }

    public static func hasDimensions(_ items: [Item]) -> Bool { items.contains(where: \.hasDimensions) }
}

extension Item {
    public var hasElectrical: Bool { voltageV != nil || currentA != nil || pitchMM != nil || !DatasetShape.blank(electricalParameters) }

    public var hasDimensions: Bool {
        widthMM != nil || heightMM != nil || depthMM != nil || lengthMM != nil || !DatasetShape.blank(dimensionsNote)
    }
}
