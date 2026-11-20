import Assistant

enum StockListEngine {
    static let labelField = CatalogFields.label
    static let categoryField = CatalogFields.category
    static let manufacturerField = CatalogFields.manufacturer
    static let numberField = CatalogFields.number
    static let quantityField = "Bestand"
    static let purchaseField = "EK netto (\u{20AC})"
    static let saleField = "VK netto (\u{20AC})"

    static func items(from records: [Record]) -> [StockItem] {
        records.compactMap { record in
            let fields = record.fields
            guard let label = fields[labelField]?.stringValue,
                  label.trimmingCharacters(in: .whitespaces).isEmpty == false else { return nil }
            return StockItem(
                id: record.id,
                label: label,
                manufacturer: fields[manufacturerField]?.stringValue,
                category: fields[categoryField]?.stringValue,
                articleNumber: fields[numberField]?.stringValue,
                quantity: fields[quantityField]?.numberValue.flatMap { Int(exactly: $0.rounded(.towardZero)) },
                purchaseNet: fields[purchaseField]?.numberValue,
                saleNet: fields[saleField]?.numberValue)
        }
    }
}
