import Core
import Foundation

public enum SourceEngine {
    public static let tableKinds: Set<String> = ["csv", "tsv", "txt", "json"]
    public static let imageKinds: Set<String> = ["png", "jpg", "jpeg", "heic", "gif", "webp", "tif", "tiff"]
    public static let documentKinds: Set<String> = ["pdf"]
    public static let cassetteNote = "kassette.json"

    public static func read(_ urls: [URL], scratch: URL) throws -> SourceInventory {
        let name = urls.first.map { $0.deletingPathExtension().lastPathComponent } ?? "Quelle"
        var inventory = SourceInventory(name: name)
        for file in try collect(urls, scratch: scratch, skipped: &inventory.skipped) {
            let kind = file.pathExtension.lowercased()
            if file.lastPathComponent.lowercased() == cassetteNote {
                inventory.enclosedProfile = PackStore.profile(data: try? Data(contentsOf: file), fallback: SourceMapping.enclosed)
            } else if tableKinds.contains(kind) {
                if let table = table(file) { inventory.tables.append(table) } else { inventory.unreadable.append(file.lastPathComponent) }
            } else if imageKinds.contains(kind) {
                inventory.images.append(file)
            } else if documentKinds.contains(kind) {
                inventory.documents.append(file)
            } else {
                inventory.skipped += 1
            }
        }
        inventory.tables = withoutTwins(inventory.tables, duplicates: &inventory.duplicates)
        return inventory
    }

    public static func withoutTwins(_ tables: [SourceTable], duplicates: inout [String: String]) -> [SourceTable] {
        func rank(_ table: SourceTable) -> Int { table.name.lowercased().hasSuffix(".json") ? 1 : 0 }
        var kept: [SourceTable] = []
        for table in tables.sorted(by: { rank($0) < rank($1) }) {
            if let twin = kept.first(where: { Set($0.columns) == Set(table.columns) && $0.rows.count == table.rows.count }) {
                duplicates[table.name] = twin.name
            } else {
                kept.append(table)
            }
        }
        return tables.filter { table in kept.contains { $0.name == table.name } }
    }

    public static func collect(_ urls: [URL], scratch: URL, skipped: inout Int) throws -> [URL] {
        let files = FileManager.default
        var found: [URL] = []
        var names = Set<String>()
        func unique(_ name: String) -> String {
            let candidate = FileName.unique((name as NSString).deletingPathExtension, ext: (name as NSString).pathExtension,
                                            separator: "-") { names.contains($0.lowercased()) }
            names.insert(candidate.lowercased())
            return candidate
        }
        for url in urls {
            let isFolder = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
            if isFolder {
                let walker = files.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])
                while let next = walker?.nextObject() as? URL {
                    guard (try? next.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true else { continue }
                    if next.pathExtension.lowercased() == "zip" {
                        found += try expand(next, scratch: scratch, unique: unique, skipped: &skipped)
                    } else {
                        names.insert(next.lastPathComponent.lowercased())
                        found.append(next)
                    }
                }
            } else if url.pathExtension.lowercased() == "zip" {
                found += try expand(url, scratch: scratch, unique: unique, skipped: &skipped)
            } else {
                names.insert(url.lastPathComponent.lowercased())
                found.append(url)
            }
        }
        return found
    }

    private static func expand(_ url: URL, scratch: URL, unique: (String) -> String, skipped: inout Int) throws -> [URL] {
        let archive = try ZipArchive(url: url)
        let folder = scratch.appendingPathComponent("quelle-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var found: [URL] = []
        for entry in archive.entries where !entry.isDirectory {
            guard let safe = ZipArchive.safeName(entry.name) else {
                skipped += 1
                continue
            }
            let target = folder.appendingPathComponent(unique(safe))
            try archive.contents(of: entry).write(to: target)
            found.append(target)
        }
        return found
    }

    public static func text(_ data: Data) -> String? {
        let bytes = [UInt8](data.prefix(2))
        if bytes == [0xFF, 0xFE] { return String(data: data.dropFirst(2), encoding: .utf16LittleEndian) }
        if bytes == [0xFE, 0xFF] { return String(data: data.dropFirst(2), encoding: .utf16BigEndian) }
        if let text = String(data: data, encoding: .utf8) { return text }
        return String(data: data, encoding: .windowsCP1252) ?? String(data: data, encoding: .isoLatin1)
    }

    public static func table(_ url: URL) -> SourceTable? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if url.pathExtension.lowercased() == "json" { return jsonTable(data, name: url.lastPathComponent) }
        guard var text = text(data) else { return nil }
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        let grid = separated(text)
        guard let header = grid.first?.map({ $0.trimmingCharacters(in: .whitespaces) }), !header.isEmpty else { return nil }
        let columns = named(header)
        let rows = grid.dropFirst().map { cells in
            Dictionary(zip(columns, cells.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }), uniquingKeysWith: { first, _ in first })
        }.filter { row in row.values.contains { !$0.isEmpty } }
        return SourceTable(name: url.lastPathComponent, columns: columns, rows: rows)
    }

    public static func separated(_ text: String) -> [[String]] {
        let first = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        let tabs = first.filter { $0 == "\t" }.count
        if tabs > 0, tabs >= first.filter({ $0 == ";" || $0 == "," }).count {
            return CSV.parse(text, delimiter: "\t")
        }
        return CSV.parse(text)
    }

    public static func named(_ header: [String]) -> [String] {
        var seen: [String: Int] = [:]
        return header.enumerated().map { index, raw in
            let base = raw.isEmpty ? "Spalte \(index + 1)" : raw
            let count = seen[base, default: 0]
            seen[base] = count + 1
            return count == 0 ? base : "\(base) \(count + 1)"
        }
    }

    public static func jsonTable(_ data: Data, name: String) -> SourceTable? {
        guard let object = try? JSONSerialization.jsonObject(with: data) else { return nil }
        let records: [[String: Any]]
        if let list = object as? [[String: Any]] {
            records = list
        } else if let dictionary = object as? [String: Any],
                  let list = dictionary.keys.sorted().compactMap({ dictionary[$0] as? [[String: Any]] }).first {
            records = list
        } else {
            return nil
        }
        var columns: [String] = []
        for record in records {
            for key in record.keys.sorted() where !columns.contains(key) { columns.append(key) }
        }
        let rows = records.map { record in
            record.mapValues { value -> String in
                if value is NSNull { return "" }
                if let string = value as? String { return string }
                if let list = value as? [Any] { return list.map { "\($0)" }.joined(separator: ", ") }
                return "\(value)"
            }
        }
        return columns.isEmpty ? nil : SourceTable(name: name, columns: columns, rows: rows)
    }

    public static let words: [SourceRole: [String]] = [
        .title: ["artikelbezeichnung", "bezeichnung", "name", "titel", "title", "artikel", "produkt", "product", "item", "beschreibung", "description", "muster", "lieferant"],
        .number: ["pos", "position", "nr", "nummer", "id", "number", "no", "#", "artikelnummer", "sku", "kennung"],
        .quantity: ["menge", "anzahl", "bestand", "stück", "stueck", "qty", "quantity", "count", "amount", "stock"],
        .unit: ["einheit", "unit", "me", "uom"],
        .group: ["hauptkategorie", "kategorie", "category", "gruppe", "group", "gewerk", "typ", "type", "art"],
        .subgroup: ["unterkategorie", "subcategory", "untergruppe", "subgroup"],
        .place: ["container", "ort", "lager", "lagerort", "box", "regal", "location", "place", "fach", "kiste"],
        .maker: ["hersteller", "manufacturer", "marke", "brand", "maker"],
        .model: ["typ modell", "modell", "model"],
        .makerNumber: ["hersteller artikelnr", "herstellernummer", "mpn", "part number"],
        .barcode: ["ean", "barcode", "gtin", "upc", "ean barcode"],
        .material: ["material", "materialien", "oberfläche", "oberflaeche", "werkstoff", "finish", "surface"],
        .color: ["farbe", "farbton", "dekor", "color", "colour", "ral"],
        .photoSource: ["quelle foto", "fotoquelle", "photo source", "bildquelle"],
        .symbol: ["sf symbol", "symbol", "sfsymbol"],
        .referenceLink: ["referenzlink", "referenz link", "reference", "reference link"],
        .link: ["produktlink", "link", "url", "shop", "website"],
        .datasheet: ["datenblatt", "datenblatt link", "datasheet", "pdf"],
        .image: ["bild", "bilddatei", "foto", "image", "photo", "picture", "datei"],
        .minimum: ["mindestbestand", "minimum", "min", "minmenge", "reorder"],
        .tags: ["tags", "schlagworte", "keywords", "stichworte"],
        .condition: ["zustand", "condition"],
        .confidence: ["konfidenz", "confidence"],
        .counted: ["menge gesichert", "gezählt", "counted"],
        .voltage: ["spannung", "spannung v", "voltage", "volt", "v"],
        .current: ["strom", "strom a", "current", "ampere", "a"],
        .pitch: ["rastermass", "rastermaß", "rastermass mm", "pitch"],
        .width: ["breite", "breite mm", "width"],
        .height: ["höhe", "hoehe", "hoehe mm", "height"],
        .depth: ["tiefe", "tiefe mm", "depth"],
        .length: ["länge", "laenge", "laenge mm", "length"],
        .electrical: ["elektrische parameter", "elektrik", "electrical"],
        .dimensions: ["bauform masse", "bauform", "maße", "masse", "abmessungen", "dimensions"],
    ]

    public static func normalized(_ header: String) -> String {
        let lowered = header.lowercased()
        let cut = lowered.components(separatedBy: "(").first ?? lowered
        let spaced = cut.map { "_-./:".contains($0) ? " " : $0 }
        return String(spaced).split(separator: " ").joined(separator: " ")
    }

    public static func suggest(_ table: SourceTable, images: [URL]) -> [SourceColumn] {
        let imageNames = Set(images.map { $0.lastPathComponent.lowercased() })
        var guesses: [(name: String, role: SourceRole, certainty: SourceCertainty)] = table.columns.map { column in
            if let hint = table.hints[column] { return (column, hint, .sure) }
            let values = table.rows.prefix(200).compactMap { $0[column] }.filter { !$0.isEmpty }
            if let guess = byName(column) { return (column, guess.0, guess.1) }
            return (column, byValues(values, imageNames: imageNames) ?? .extra, .guess)
        }
        var taken: [SourceRole: Int] = [:]
        for (index, guess) in guesses.enumerated() where guess.role.once {
            if let other = taken[guess.role] {
                if guesses[other].certainty >= guess.certainty {
                    guesses[index].role = .extra
                    continue
                }
                guesses[other].role = .extra
            }
            taken[guess.role] = index
        }
        if taken[.title] == nil, let index = longestText(table, among: guesses) {
            guesses[index].role = .title
            guesses[index].certainty = .guess
        }
        return guesses.map { guess in
            let samples = Array(table.rows.compactMap { $0[guess.name] }.filter { !$0.isEmpty }.prefix(3))
            return SourceColumn(name: guess.name, role: guess.role, certainty: guess.role == .extra ? .guess : guess.certainty, samples: samples,
                                key: table.columnKeys[guess.name])
        }
    }

    public static func byName(_ column: String) -> (SourceRole, SourceCertainty)? {
        let key = normalized(column)
        guard !key.isEmpty else { return nil }
        for role in SourceRole.allCases {
            if words[role]?.contains(key) == true { return (role, .sure) }
        }
        let tokens = Set(key.split(separator: " ").map(String.init))
        for role in SourceRole.allCases {
            guard let list = words[role] else { continue }
            if list.contains(where: { $0.count > 2 && !$0.contains(" ") && tokens.contains($0) }) { return (role, .likely) }
        }
        return nil
    }

    public static func byValues(_ values: [String], imageNames: Set<String>) -> SourceRole? {
        guard !values.isEmpty else { return nil }
        let all = { (test: (String) -> Bool) in values.allSatisfy(test) }
        if all({ imageNames.contains(($0 as NSString).lastPathComponent.lowercased()) }) { return .image }
        if all({ $0.lowercased().hasPrefix("http") }) {
            return values.allSatisfy { $0.lowercased().contains(".pdf") } ? .datasheet : .link
        }
        if all({ $0.allSatisfy(\.isNumber) && [8, 12, 13, 14].contains($0.count) }) { return .barcode }
        return nil
    }

    public static func longestText(_ table: SourceTable, among guesses: [(name: String, role: SourceRole, certainty: SourceCertainty)]) -> Int? {
        let candidates = guesses.indices.filter { guesses[$0].role == .extra }
        return candidates.max { left, right in
            average(table, guesses[left].name) < average(table, guesses[right].name)
        }.flatMap { average(table, guesses[$0].name) > 3 ? $0 : nil }
    }

    private static func average(_ table: SourceTable, _ column: String) -> Double {
        let values = table.rows.prefix(200).compactMap { $0[column] }.filter { !$0.isEmpty && NumberText.parse($0) == nil }
        guard !values.isEmpty else { return 0 }
        return Double(values.map(\.count).reduce(0, +)) / Double(values.count)
    }
}
