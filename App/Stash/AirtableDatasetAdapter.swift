import Airtable
import Assistant
import Foundation
import Hub
import Stash

struct AirtableDatasetAdapter: DatasetSourcePort {
    static let kind = "airtable"
    static let name = "Airtable"
    static let baseSlot = "base"
    static let attachmentType = "multipleAttachments"
    static let fieldHints: [String: SourceRole] = ["barcode": .barcode, "url": .link]

    let inlet: String
    let title: String
    private let client: TableClient
    private let keychain: any KeychainPort

    init(inlet: Inlet, keychain: any KeychainPort, http: any Assistant.HttpPort) {
        self.inlet = inlet.id
        title = inlet.title.isEmpty ? Self.name : inlet.title
        client = TableClient(credentials: Airtable.CredentialsStore(keychain: keychain, inlet: inlet.id), http: http)
        self.keychain = keychain
    }

    var kind: String { Self.kind }

    func preset() -> String {
        ((try? keychain.get(KeySlot(inlet: inlet, name: Self.baseSlot))) ?? nil)?.trimmingCharacters(in: .whitespaces) ?? ""
    }

    func spaces() async throws -> [SourceChoice] {
        try await translated { try await client.spaces().map { SourceChoice(id: $0.id, name: $0.name) } }
    }

    func sheets(in space: String) async throws -> [SourceSheet] {
        try await translated {
            try await client.schema(space: space).map { table in
                SourceSheet(id: table.id, name: table.name, views: table.views.map { SourceChoice(id: $0.id, name: $0.name) },
                            fieldCount: table.fields.count)
            }
        }
    }

    func pull(_ link: DatasetLink, since: Date?, progress: @escaping @Sendable (Int) -> Void) async throws -> SourcePull {
        try await translated {
            let started = Date()
            let tables = try await client.schema(space: link.space)
            guard let schema = tables.first(where: { $0.id == link.table }) ?? tables.first(where: { $0.name == link.table }) else {
                throw SourceFailure.notFound
            }
            let rows = try await client.rows(space: link.space, table: schema.id, view: link.view,
                                             fieldIDs: schema.fields.map(\.id), since: since, progress: progress)
            let names = try await linkedNames(schema, among: tables, space: link.space)
            return Self.pulled(schema, rows: rows, names: names, fetched: started, complete: since == nil)
        }
    }

    func fetch(_ files: [SourceFile], into folder: URL) async throws -> [String: URL] {
        try await translated {
            var found: [String: URL] = [:]
            let home = folder.standardizedFileURL
            for file in files where found[file.name] == nil {
                let target = home.appendingPathComponent(file.name).standardizedFileURL
                guard target.deletingLastPathComponent() == home else { continue }
                if FileManager.default.fileExists(atPath: target.path) {
                    found[file.name] = target
                    continue
                }
                do {
                    try await client.download(AttachmentRef(id: file.id, url: file.remote, filename: file.name, type: file.type), to: target)
                    found[file.name] = target
                } catch let failure as TableFailure where !Self.passes(failure) {
                    continue
                }
            }
            return found
        }
    }

    private func linkedNames(_ schema: TableSchema, among tables: [TableSchema], space: String) async throws -> [String: [String: String]] {
        var names: [String: [String: String]] = [:]
        for field in schema.fields {
            guard let linked = field.linkedTable, names[linked] == nil,
                  let target = tables.first(where: { $0.id == linked }), !target.primaryField.isEmpty else { continue }
            names[linked] = try await client.names(space: space, table: target.id, primaryField: target.primaryField)
        }
        return names
    }

    static func pulled(_ schema: TableSchema, rows: [TableRow], names: [String: [String: String]], fetched: Date,
                       complete: Bool) -> SourcePull {
        var files: [String: SourceFile] = [:]
        var pictures: Set<String> = []
        var papers: Set<String> = []
        var lines: [[String: String]] = []
        for row in rows {
            var line: [String: String] = [:]
            for field in schema.fields {
                guard let cell = row.cells[field.id] else { continue }
                let text = CellEngine.text(cell, field: field, names: field.linkedTable.flatMap { names[$0] } ?? [:])
                if !text.isEmpty { line[field.name] = text }
                for file in attachments(cell) {
                    files[file.name] = file
                    if file.isImage { pictures.insert(field.name) } else { papers.insert(field.name) }
                }
            }
            lines.append(line)
        }
        var hints: [String: SourceRole] = [:]
        for field in schema.fields {
            if let role = fieldHints[field.type] {
                hints[field.name] = role
            } else if field.type == attachmentType, pictures.contains(field.name) || papers.contains(field.name) {
                hints[field.name] = pictures.contains(field.name) ? .image : .datasheet
            }
        }
        let table = SourceTable(name: schema.name, columns: schema.fields.map(\.name), rows: lines, keys: rows.map(\.id),
                                columnKeys: Dictionary(schema.fields.map { ($0.name, $0.id) }) { first, _ in first }, hints: hints)
        return SourcePull(table: table, files: files, fetched: fetched, complete: complete)
    }

    static func attachments(_ cell: Cell) -> [SourceFile] {
        switch cell {
        case .files(let refs):
            refs.map { SourceFile(id: $0.id, name: CellEngine.localName($0), remote: $0.url, type: $0.type) }
        case .list(let items):
            items.flatMap(attachments)
        default:
            []
        }
    }

    static func passes(_ failure: TableFailure) -> Bool {
        switch failure {
        case .offline, .rateLimited, .notConnected: true
        default: false
        }
    }

    static func failure(_ error: any Error) -> SourceFailure {
        if let failure = error as? SourceFailure { return failure }
        guard let table = error as? TableFailure else {
            if error is CancellationError { return .offline }
            return .unreadable(String(describing: error))
        }
        switch table {
        case .notConnected: return .notConnected
        case .offline: return .offline
        case .rateLimited(let seconds): return .rateLimited(seconds: seconds)
        case .denied: return .denied
        case .notFound: return .notFound
        case .scopeMissing: return .scopeMissing
        case .unreadable(let detail): return .unreadable(detail)
        case .http(let status): return .unreadable("HTTP " + String(status))
        }
    }

    private func translated<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch {
            throw Self.failure(error)
        }
    }
}
