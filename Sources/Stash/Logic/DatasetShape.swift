import Foundation

public enum DatasetShape {
    public static let ungrouped = "Ohne Gruppe"

    public static func groups(of items: [Item]) -> [String] {
        Set(items.map(\.mainCategory)).filter { !$0.isEmpty }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    public static func hasUngrouped(_ items: [Item]) -> Bool { items.contains { $0.mainCategory.isEmpty } }

    public static func hasElectrical(_ items: [Item]) -> Bool { items.contains(where: \.hasElectrical) }

    public static func hasDimensions(_ items: [Item]) -> Bool { items.contains(where: \.hasDimensions) }
}

extension Item {
    public var hasElectrical: Bool { voltageV != nil || currentA != nil || pitchMM != nil || !electricalParameters.isEmpty }

    public var hasDimensions: Bool {
        widthMM != nil || heightMM != nil || depthMM != nil || lengthMM != nil || !dimensionsNote.isEmpty
    }
}
