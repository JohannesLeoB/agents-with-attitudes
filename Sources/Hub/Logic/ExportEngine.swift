import Core
import Foundation

enum ExportEngine {
    static let formatVersion = 1

    static let secretMarks = [
        "password", "passwd", "passphrase", "secret", "token", "apikey", "api_key", "credential", "authorization", "bearer",
        "keychain", "privatekey", "private_key", "accesskey", "access_key", "refresh", "cookie",
    ]

    static let profilePrefixes = ["settings.identity."]
    static let companyPrefixes = ["settings.company.", "settings.imprint."]
    static let mailboxPrefix = "settings.mailbox."
    static let appExact: Set<String> = ["appearance", "settings.startView", "google.drive.projectsRoot"]
    static let appPrefixes = [
        "settings.lock.", "settings.privacy.", "settings.contacts.source.", "cadence|", "lastsync|", AppIdentity.estimateStoredName + ".",
    ]

    static func isSecret(_ name: String) -> Bool {
        let lowered = name.lowercased()
        return secretMarks.contains { lowered.contains($0) }
    }

    static func fileName(at date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return "alfa_os-Export-" + formatter.string(from: date) + ".zip"
    }

    static func component(_ text: String) -> String {
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-@")
        let mapped = String(text.map { allowed.contains($0) ? $0 : "_" })
        let trimmed = mapped.drop { $0 == "." }
        return trimmed.isEmpty ? "_" : String(trimmed)
    }

    static func files(from source: ExportSource) -> [ZipArchive.File] {
        var collected = Collector()
        settingFiles(source.settings, into: &collected)
        collected.add("contacts.json", contacts(source.contacts))
        collected.add("templates.json", json(source.templates.sorted()))
        for table in ExportTable.allCases {
            tableFiles(table, rows: source.tables[table] ?? [], into: &collected)
        }
        for mail in source.rawMails {
            collected.add("mail/\(component(mail.connector))/pop/\(component(mail.id)).eml", mail.data)
        }
        let listing = collected.files.map { ["path": $0.path, "bytes": $0.data.count] as [String: Any] }
        let manifest: [String: Any] = [
            "app": "alfa_os",
            "formatVersion": formatVersion,
            "generatedAt": ISO8601DateFormatter().string(from: source.generatedAt),
            "files": listing,
            "excluded": ["keychain", "tokens", "passwords", "apiKeys"],
        ]
        collected.add("manifest.json", json(manifest))
        return collected.files
    }

    private struct Collector {
        var files: [ZipArchive.File] = []
        var taken: Set<String> = []

        mutating func add(_ path: String, _ data: Data) {
            var name = path
            var number = 2
            let stem = (path as NSString).deletingPathExtension
            let suffix = (path as NSString).pathExtension
            while taken.contains(name.lowercased()) {
                name = stem + "-" + String(number) + (suffix.isEmpty ? "" : "." + suffix)
                number += 1
            }
            taken.insert(name.lowercased())
            files.append(ZipArchive.File(path: name, data: data))
        }
    }

    private static func json(_ value: Any) -> Data {
        let clean = scrub(value, dropping: [])
        let options: JSONSerialization.WritingOptions = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard JSONSerialization.isValidJSONObject(clean),
              let data = try? JSONSerialization.data(withJSONObject: clean, options: options) else { return Data("null".utf8) }
        return data
    }

    static func scrub(_ value: Any, dropping extra: Set<String>) -> Any {
        if let dictionary = value as? [String: Any] {
            var result: [String: Any] = [:]
            for (name, item) in dictionary where !isSecret(name) && !extra.contains(name) {
                result[name] = scrub(item, dropping: extra)
            }
            return result
        }
        if let list = value as? [Any] { return list.map { scrub($0, dropping: extra) } }
        return value
    }

    private static func parsed(_ data: Data) -> Any? {
        try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    }

    private static func contacts(_ data: Data?) -> Data {
        json(data.flatMap(parsed) ?? [Any]())
    }

    private static func settingFiles(_ settings: [String: Data], into collected: inout Collector) {
        var profile: [String: Any] = [:]
        var company: [String: Any] = [:]
        var app: [String: Any] = [:]
        var mailboxes: [String: [String: Any]] = [:]
        for (name, data) in settings where !isSecret(name) {
            guard let value = parsed(data) else { continue }
            if profilePrefixes.contains(where: { name.hasPrefix($0) }) {
                profile[name] = value
            } else if companyPrefixes.contains(where: { name.hasPrefix($0) }) {
                company[name] = value
            } else if name.hasPrefix(mailboxPrefix) {
                let rest = name.dropFirst(mailboxPrefix.count)
                guard let dot = rest.firstIndex(of: ".") else { continue }
                mailboxes[String(rest[rest.index(after: dot)...]), default: [:]][String(rest[..<dot])] = value
            } else if appExact.contains(name) || appPrefixes.contains(where: { name.hasPrefix($0) }) {
                app[name] = value
            }
        }
        collected.add("profile.json", json(profile))
        collected.add("company.json", json(company))
        collected.add("mailboxes.json", json(mailboxes))
        collected.add("settings.json", json(app))
    }

    private static func tableFiles(_ table: ExportTable, rows: [ExportRow], into collected: inout Collector) {
        let objects = rows.map { object($0, of: table) }
        guard let column = table.connectorColumn else {
            collected.add(table.path, json(objects))
            return
        }
        var groups: [String: [[String: Any]]] = [:]
        for (row, object) in zip(rows, objects) {
            var connector = ""
            if case .text(let text)? = row[column] { connector = text }
            groups[connector, default: []].append(object)
        }
        for connector in groups.keys.sorted() {
            collected.add(table.path.replacingOccurrences(of: "{inlet}", with: component(connector)), json(groups[connector] ?? []))
        }
    }

    private static func object(_ row: ExportRow, of table: ExportTable) -> [String: Any] {
        var result: [String: Any] = [:]
        for column in table.columns where !isSecret(column) {
            guard let value = row[column] else { continue }
            if table.jsonColumns.contains(column) {
                let decoded = bytes(value).flatMap(parsed).map { scrub($0, dropping: table.droppedKeys) } ?? NSNull()
                if column == table.mergedColumn, let merged = decoded as? [String: Any] {
                    result.merge(merged) { _, new in new }
                } else {
                    result[column] = decoded
                }
            } else {
                result[column] = plain(value)
            }
        }
        return result
    }

    private static func bytes(_ value: ExportValue) -> Data? {
        switch value {
        case .blob(let data): data
        case .text(let text): Data(text.utf8)
        default: nil
        }
    }

    private static func plain(_ value: ExportValue) -> Any {
        switch value {
        case .null: NSNull()
        case .integer(let number): number
        case .real(let number): number
        case .text(let text): text
        case .blob(let data): data.base64EncodedString()
        }
    }
}
