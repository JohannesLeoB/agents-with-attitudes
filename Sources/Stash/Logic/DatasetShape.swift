import Foundation

enum DatasetShape {
    static let ungrouped = "Ohne Gruppe"

    static func groups(of items: [Item]) -> [String] {
        Set(items.map(\.mainCategory)).filter { !$0.isEmpty }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    static func hasUngrouped(_ items: [Item]) -> Bool { items.contains { $0.mainCategory.isEmpty } }

    static func hasElectrical(_ items: [Item]) -> Bool { items.contains(where: \.hasElectrical) }

    static func hasDimensions(_ items: [Item]) -> Bool { items.contains(where: \.hasDimensions) }
}

extension Item {
    var hasElectrical: Bool { voltageV != nil || currentA != nil || pitchMM != nil || !electricalParameters.isEmpty }

    var hasDimensions: Bool {
        widthMM != nil || heightMM != nil || depthMM != nil || lengthMM != nil || !dimensionsNote.isEmpty
    }
}
