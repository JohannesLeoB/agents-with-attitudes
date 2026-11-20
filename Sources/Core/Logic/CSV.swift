import Foundation

public enum CSV {
    public static func detectDelimiter(_ text: String) -> Character {
        let firstLine = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        return firstLine.filter { $0 == ";" }.count >= firstLine.filter { $0 == "," }.count ? ";" : ","
    }

    public static func parse(_ rawText: String, delimiter forced: Character? = nil) -> [[String]] {
        var text = rawText
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        let delimiter = forced ?? detectDelimiter(text)

        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        let chars = Array(text)
        var i = 0

        func endField() { row.append(field); field = "" }
        func endRow() {
            endField()

            if !(row.count == 1 && row[0].isEmpty) { rows.append(row) }
            row = []
        }

        while i < chars.count {
            let c = chars[i]
            if inQuotes {
                if c == "\"" {
                    if i + 1 < chars.count, chars[i + 1] == "\"" { field.append("\""); i += 1 }
                    else { inQuotes = false }
                } else {
                    field.append(c)
                }
            } else if c == "\"" {
                inQuotes = true
            } else if c == delimiter {
                endField()
            } else if c == "\n" || c == "\r" || c == "\r\n" {
                endRow()
            } else {
                field.append(c)
            }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty { endRow() }
        return rows
    }

    public static func parseRecords(_ text: String) -> [[String: String]] {
        let rows = parse(text)
        guard let header = rows.first else { return [] }
        let names = header.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        return rows.dropFirst().map { cells in
            var record: [String: String] = [:]
            for (index, name) in names.enumerated() where index < cells.count { record[name] = cells[index] }
            return record
        }
    }

    public static func escape(_ value: String, delimiter: Character = ";") -> String {
        if value.contains(delimiter) || value.contains("\"") || value.contains("\n") || value.contains("\r") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }

    public static func text(header: [String], rows: [[String]]) -> String {
        ([header] + rows).map { $0.map { escape($0) }.joined(separator: ";") }.joined(separator: "\n") + "\n"
    }

    public static func serialize(header: [String], rows: [[String]]) -> Data {
        Data(("\u{FEFF}" + text(header: header, rows: rows)).utf8)
    }
}
