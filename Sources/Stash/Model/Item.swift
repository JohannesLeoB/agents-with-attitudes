import Foundation
import SwiftData

@Model
final class Item {
    @Attribute(.unique, originalName: "pos") var position: Int
    var container: String
    @Attribute(originalName: "hauptkategorie") var mainCategory: String
    @Attribute(originalName: "unterkategorie") var subcategory: String
    @Attribute(originalName: "bezeichnung") var name: String
    @Attribute(originalName: "menge") var quantity: Int
    @Attribute(originalName: "mengeGesichert") var quantityConfirmed: String
    @Attribute(originalName: "bauformMasse") var dimensionsNote: String
    @Attribute(originalName: "elektrischeParameter") var electricalParameters: String
    @Attribute(originalName: "hersteller") var manufacturer: String
    @Attribute(originalName: "typModell") var modelType: String
    @Attribute(originalName: "herstellerArtikelnr") var manufacturerNumber: String
    var ean: String
    @Attribute(originalName: "einheit") var unit: String
    @Attribute(originalName: "breiteMM") var widthMM: Double?
    @Attribute(originalName: "hoeheMM") var heightMM: Double?
    @Attribute(originalName: "tiefeMM") var depthMM: Double?
    @Attribute(originalName: "laengeMM") var lengthMM: Double?

    @Attribute(originalName: "spannungV") var voltageV: Double?
    @Attribute(originalName: "stromA") var currentA: Double?
    @Attribute(originalName: "rastermassMM") var pitchMM: Double?
    var tags: String
    @Attribute(originalName: "produktlink") var productLink: String
    @Attribute(originalName: "datenblattLink") var datasheetLink: String
    @Attribute(originalName: "zustand") var condition: String
    @Attribute(originalName: "konfidenz") var confidence: String
    @Attribute(originalName: "quelleFoto") var photoSource: String
    var sfSymbol: String
    @Attribute(originalName: "referenzlink") var referenceLink: String
    @Attribute(originalName: "bilddatei") var imageFile: String

    @Attribute(originalName: "minMenge") var minQuantity: Int = 0
    var statusRaw: String = ItemStatus.active.rawValue

    @Attribute(originalName: "weitereBilder") var extraImages: String = ""
    var targetQuantity: Int = 0
    var extraFieldsJSON: String = ""
    var customRank: Int = 0
    var sourceKey: String = ""
    var originJSON: String = ""

    init(position: Int) {
        self.position = position
        container = ""
        mainCategory = MainCategory.electrical.rawValue
        subcategory = ""
        name = ""
        quantity = 1
        quantityConfirmed = "Ja"
        dimensionsNote = ""
        electricalParameters = ""
        manufacturer = "Generic"
        modelType = ""
        manufacturerNumber = ""
        ean = ""
        unit = "Stk"
        tags = ""
        productLink = ""
        datasheetLink = ""
        condition = "neu"
        confidence = "hoch"
        photoSource = ""
        sfSymbol = "shippingbox"
        referenceLink = ""
        imageFile = ""
    }
}

extension Item {
    func clearDefaults() {
        mainCategory = ""
        quantity = 0
        quantityConfirmed = ""
        manufacturer = ""
        unit = ""
        condition = ""
        confidence = ""
        sfSymbol = ""
    }
}

extension Item {
    var category: MainCategory? { MainCategory(rawValue: mainCategory) }

    var isQuantityConfirmed: Bool { quantityConfirmed.hasPrefix("Ja") }

    var quantityNote: String? {
        guard let open = quantityConfirmed.firstIndex(of: "("),
              let close = quantityConfirmed.lastIndex(of: ")"), open < close else { return nil }
        return String(quantityConfirmed[quantityConfirmed.index(after: open)..<close])
    }

    var status: ItemStatus {
        get { ItemStatus(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue }
    }

    var sku: String { String(format: "IN-%03d", position) }

    var extraImageList: [String] {
        extraImages.split(separator: "|").map(String.init).filter { !$0.isEmpty }
    }

    var isBelowMinimum: Bool { minQuantity > 0 && quantity < minQuantity }

    var tagList: [String] {
        tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    var quantityText: String { quantityText(locale: .current) }

    func quantityText(locale: Locale) -> String { StashText.join(["\(StashText.grouped(quantity, locale: locale))", unit], separator: " ") }

    var searchHaystack: String {
        [String(position), name, container, mainCategory, subcategory, tags, manufacturer,
         modelType, manufacturerNumber, ean, dimensionsNote, electricalParameters]
            .joined(separator: " ")
    }
}

extension Item {
    static let columns: [String] = [
        "Pos", "Container", "Hauptkategorie", "Unterkategorie", "Artikelbezeichnung", "Menge",
        "Menge_gesichert", "Bauform_Masse", "Elektrische_Parameter", "Hersteller", "Typ_Modell",
        "Hersteller_Artikelnr", "EAN_Barcode", "Einheit", "Breite_mm", "Hoehe_mm", "Tiefe_mm",
        "Laenge_mm", "Spannung_V", "Strom_A", "Rastermass_mm", "Tags", "Produktlink",
        "Datenblatt_Link", "Zustand", "Konfidenz", "Quelle_Foto", "SF_Symbol", "Referenzlink",
        "Bilddatei"
    ]

    static let numericColumns: Set<String> = [
        "Pos", "Menge", "Breite_mm", "Hoehe_mm", "Tiefe_mm", "Laenge_mm",
        "Spannung_V", "Strom_A", "Rastermass_mm"
    ]

    var exportValues: [String] {
        [
            String(position), container, mainCategory, subcategory, name, String(quantity),
            quantityConfirmed, dimensionsNote, electricalParameters, manufacturer, modelType,
            manufacturerNumber, ean, unit, NumberText.format(widthMM), NumberText.format(heightMM),
            NumberText.format(depthMM), NumberText.format(lengthMM), NumberText.format(voltageV), NumberText.format(currentA),
            NumberText.format(pitchMM), tags, productLink, datasheetLink, condition, confidence,
            photoSource, sfSymbol, referenceLink, imageFile
        ]
    }

    func update(from row: [String: String]) {
        func has(_ key: String) -> Bool { row[key] != nil }
        func text(_ key: String) -> String { (row[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        func set(_ key: String, _ target: inout String) { if has(key) { target = text(key) } }
        func number(_ key: String, _ target: inout Double?) { if has(key) { target = NumberText.parse(text(key)) } }
        set("Container", &container)
        set("Hauptkategorie", &mainCategory)
        set("Unterkategorie", &subcategory)
        set("Artikelbezeichnung", &name)
        name = StashText.clip(name, to: StashText.maxNameLength)
        if has("Menge") { quantity = NumberText.parse(text("Menge")).flatMap(NumberText.count) ?? 1 }
        set("Menge_gesichert", &quantityConfirmed)
        set("Bauform_Masse", &dimensionsNote)
        set("Elektrische_Parameter", &electricalParameters)
        set("Hersteller", &manufacturer)
        set("Typ_Modell", &modelType)
        set("Hersteller_Artikelnr", &manufacturerNumber)
        set("EAN_Barcode", &ean)
        set("Einheit", &unit)
        number("Breite_mm", &widthMM)
        number("Hoehe_mm", &heightMM)
        number("Tiefe_mm", &depthMM)
        number("Laenge_mm", &lengthMM)
        number("Spannung_V", &voltageV)
        number("Strom_A", &currentA)
        number("Rastermass_mm", &pitchMM)
        set("Tags", &tags)
        set("Produktlink", &productLink)
        set("Datenblatt_Link", &datasheetLink)
        set("Zustand", &condition)
        set("Konfidenz", &confidence)
        set("Quelle_Foto", &photoSource)
        set("SF_Symbol", &sfSymbol)
        set("Referenzlink", &referenceLink)
        set("Bilddatei", &imageFile)
        if let minimum = Int(text("Mindestbestand")) { minQuantity = max(0, minimum) }
        if let target = Int(text("Sollbestand")) { targetQuantity = max(0, target) }
        if let status = ItemStatus(rawValue: text("Status")) { statusRaw = status.rawValue }
        absorbExtraColumns(from: row)
    }
}

extension Item {
    static let stockColumns = ["Status", "Mindestbestand", "Sollbestand"]
    static let reservedColumns: Set<String> = Set(columns).union(stockColumns).union(["Weitere_Bilder"])

    var extraFields: [String: String] {
        get {
            guard !extraFieldsJSON.isEmpty, let data = extraFieldsJSON.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: String] else { return [:] }
            return object
        }
        set {
            guard !newValue.isEmpty, let data = try? JSONSerialization.data(withJSONObject: newValue, options: [.sortedKeys]) else {
                extraFieldsJSON = ""
                return
            }
            extraFieldsJSON = String(decoding: data, as: UTF8.self)
        }
    }

    func absorbExtraColumns(from row: [String: String]) {
        var fields = extraFields
        for (key, raw) in row where !key.isEmpty && !Self.reservedColumns.contains(key) {
            let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if value.isEmpty { fields.removeValue(forKey: key) } else { fields[key] = value }
        }
        if fields != extraFields { extraFields = fields }
    }

    static func extraColumns(of items: [Item]) -> [String] {
        Set(items.flatMap { $0.extraFields.keys }).sorted()
    }
}

extension Item {
    func setQuantityConfirmed(_ confirmed: Bool) {
        let rest: String
        if let open = quantityConfirmed.firstIndex(of: "(") { rest = " " + quantityConfirmed[open...] } else { rest = "" }
        quantityConfirmed = (confirmed ? "Ja" : "Nein") + rest
    }
}
