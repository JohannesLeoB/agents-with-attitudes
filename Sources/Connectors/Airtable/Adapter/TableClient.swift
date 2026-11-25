import Core
import Foundation

public struct TableClient: Sendable {
    static let endpoint = "https://api.airtable.com/v0"
    static let metaKey = "meta"
    static let metaScope = "schema.bases:read"
    static let pageSize = 100
    static let longURL = 2000

    private let credentials: any CredentialsPort
    private let http: any HttpPort
    private let pace: RequestPace

    public init(credentials: any CredentialsPort, http: any HttpPort, pace: RequestPace = .shared) {
        self.credentials = credentials
        self.http = http
        self.pace = pace
    }

    public struct Identity: Equatable, Sendable, Decodable {
        public let id: String
        public let scopes: [String]

        public init(id: String, scopes: [String]) {
            self.id = id
            self.scopes = scopes
        }

        private enum CodingKeys: String, CodingKey {
            case id, scopes
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(String.self, forKey: .id)
            scopes = try container.decodeIfPresent([String].self, forKey: .scopes) ?? []
        }
    }

    public func whoami() async throws -> Identity {
        let data = try await send(URL(string: "\(Self.endpoint)/meta/whoami"), base: Self.metaKey, meta: true)
        return try decode(Identity.self, from: data)
    }

    public func spaces() async throws -> [AirtableSpace] {
        var found: [AirtableSpace] = []
        var offset: String?
        repeat {
            var components = URLComponents(string: "\(Self.endpoint)/meta/bases")
            if let offset { components?.queryItems = [URLQueryItem(name: "offset", value: offset)] }
            let data = try await send(components?.url, base: Self.metaKey, meta: true)
            let page = try decode(SpacePage.self, from: data)
            found += page.bases
            offset = page.offset
        } while offset != nil
        return found
    }

    public func schema(space: String) async throws -> [TableSchema] {
        let data = try await send(URL(string: "\(Self.endpoint)/meta/bases/\(space)/tables"), base: space, meta: true)
        return try decode(SchemaPage.self, from: data).tables
    }

    public func rows(space: String, table: String, view: String? = nil, fieldIDs: [String] = [], since: Date? = nil,
                     progress: @escaping @Sendable (Int) -> Void = { _ in }) async throws -> [TableRecord] {
        var found: [TableRecord] = []
        var offset: String?
        repeat {
            let page = try await rowPage(space: space, table: table, view: view, fieldIDs: fieldIDs, since: since, offset: offset)
            found += page.records.map(\.row)
            offset = page.offset
            progress(found.count)
        } while offset != nil
        return found
    }

    /// The base as it comes, one file per table with its records as the API returns them.
    /// Without named tables it reads the schema first and copies every table; a key without schema access names its tables.
    public func copy(space: String, tables named: [String] = [], into folder: URL) async throws -> [String: Int] {
        var tables = named.map { (id: $0, name: $0) }
        if named.isEmpty {
            let schema = try await send(URL(string: "\(Self.endpoint)/meta/bases/\(space)/tables"), base: space, meta: true)
            try Self.write(schema, to: folder.appendingPathComponent("schema.json"))
            tables = try decode(SchemaPage.self, from: schema).tables.map { (id: $0.id, name: $0.name) }
        }
        var counts: [String: Int] = [:]
        for table in tables {
            var records: [Any] = []
            var offset: String?
            repeat {
                var components = URLComponents(string: "\(Self.endpoint)/\(space)/\(table.id)")
                components?.queryItems = [URLQueryItem(name: "pageSize", value: String(Self.pageSize))]
                    + (offset.map { [URLQueryItem(name: "offset", value: $0)] } ?? [])
                let page = try JSONSerialization.jsonObject(with: try await send(components?.url, base: space, meta: false)) as? [String: Any]
                records += page?["records"] as? [Any] ?? []
                offset = page?["offset"] as? String
            } while offset != nil
            let body: [String: Any] = ["id": table.id, "table": table.name, "records": records]
            try Self.write(try JSONSerialization.data(withJSONObject: body, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]),
                           to: folder.appendingPathComponent(table.id + ".json"))
            counts[table.name] = records.count
        }
        return counts
    }

    public func names(space: String, table: String, primaryField: String) async throws -> [String: String] {
        let rows = try await rows(space: space, table: table, fieldIDs: [primaryField])
        var names: [String: String] = [:]
        for row in rows {
            guard let cell = row.cells[primaryField] else { continue }
            names[row.id] = CellEngine.text(cell, field: nil)
        }
        return names
    }

    public func download(_ refs: [AttachmentRef], into folder: URL) async throws -> FetchedFiles {
        var fetched = FetchedFiles()
        var missing = 0
        for ref in refs {
            let target = folder.appendingPathComponent(ref.filename)
            if FileManager.default.fileExists(atPath: target.path) {
                fetched.found[ref.filename] = target
                continue
            }
            let data: Data
            do {
                data = try await content(of: ref)
            } catch let failure as TableFailure {
                if Self.fleeting(failure) { missing += 1 } else { fetched.skipped.append(ref.filename) }
                continue
            }
            guard (try? Self.write(data, to: target)) != nil else {
                fetched.skipped.append(ref.filename)
                continue
            }
            fetched.found[ref.filename] = target
        }
        guard missing == 0 else { throw TableFailure.missingFiles(missing) }
        return fetched
    }

    static func fleeting(_ failure: TableFailure) -> Bool {
        switch failure {
        case .http(let status): !(400...499).contains(status) || status == 408 || status == 429
        case .denied, .notFound, .scopeMissing: false
        default: true
        }
    }

    private func content(of ref: AttachmentRef) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await http.data(for: URLRequest(url: ref.url))
        } catch {
            throw Self.translate(error)
        }
        guard let reply = response as? HTTPURLResponse else { throw TableFailure.unreadable("response") }
        guard (200...299).contains(reply.statusCode) else { throw Self.failure(status: reply.statusCode, body: data, meta: false) }
        return data
    }

    private static func write(_ data: Data, to destination: URL) throws {
        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: destination, options: .atomic)
    }

    private func rowPage(space: String, table: String, view: String?, fieldIDs: [String], since: Date?,
                         offset: String?) async throws -> RowPage {
        var query = [URLQueryItem(name: "pageSize", value: String(Self.pageSize)),
                     URLQueryItem(name: "returnFieldsByFieldId", value: "true")]
        fieldIDs.forEach { query.append(URLQueryItem(name: "fields[]", value: $0)) }
        if let view { query.append(URLQueryItem(name: "view", value: view)) }
        if let since { query.append(URLQueryItem(name: "filterByFormula", value: Self.formula(since: since))) }
        if let offset { query.append(URLQueryItem(name: "offset", value: offset)) }
        let encoded = table.addingPercentEncoding(withAllowedCharacters: CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? table
        var components = URLComponents(string: "\(Self.endpoint)/\(space)/\(encoded)")
        components?.queryItems = query
        guard let url = components?.url else { throw TableFailure.unreadable("url") }
        if url.absoluteString.count <= Self.longURL {
            return try decode(RowPage.self, from: try await send(url, base: space, meta: false))
        }
        var body: [String: Any] = ["pageSize": Self.pageSize, "returnFieldsByFieldId": true, "fields": fieldIDs]
        if let view { body["view"] = view }
        if let since { body["filterByFormula"] = Self.formula(since: since) }
        if let offset { body["offset"] = offset }
        let post = URL(string: "\(Self.endpoint)/\(space)/\(encoded)/listRecords")
        return try decode(RowPage.self, from: try await send(post, base: space, meta: false, body: body))
    }

    static func formula(since: Date) -> String {
        "IS_AFTER(LAST_MODIFIED_TIME(),'\(Format.isoString(since, fractional: true))')"
    }

    private func send(_ url: URL?, base: String, meta: Bool, body: [String: Any]? = nil) async throws -> Data {
        guard let held = try? credentials.load() else { throw TableFailure.notConnected }
        guard let url else { throw TableFailure.unreadable("url") }
        var request = URLRequest(url: url)
        request.httpMethod = body == nil ? "GET" : "POST"
        request.setValue("Bearer \(held.token)", forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        let sent = request
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await pace.run(base: base, token: held.token) { try await http.data(for: sent) }
        } catch let failure as TableFailure {
            throw failure
        } catch {
            throw Self.translate(error)
        }
        guard let reply = response as? HTTPURLResponse else { throw TableFailure.unreadable("response") }
        guard (200...299).contains(reply.statusCode) else { throw Self.failure(status: reply.statusCode, body: data, meta: meta) }
        return data
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw TableFailure.unreadable(String(describing: type))
        }
    }

    static func translate(_ error: any Error) -> TableFailure {
        if error is CancellationError { return .offline }
        guard let url = error as? URLError else { return .unreadable(error.localizedDescription) }
        switch url.code {
        case .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
            return .offline
        default: return .unreadable(url.localizedDescription)
        }
    }

    static func failure(status: Int, body: Data, meta: Bool) -> TableFailure {
        switch status {
        case 401, 403:
            if meta, errorType(in: body).hasPrefix("INVALID_PERMISSIONS") { return .scopeMissing(metaScope) }
            return .denied
        case 404: return .notFound
        default: return .http(status)
        }
    }

    private static func errorType(in body: Data) -> String {
        guard let decoded = try? JSONDecoder().decode(ErrorBody.self, from: body) else { return "" }
        return decoded.error?.type ?? ""
    }

    private struct ErrorBody: Decodable {
        struct Inner: Decodable {
            let type: String?
        }

        let error: Inner?
    }

    private struct SpacePage: Decodable {
        let bases: [AirtableSpace]
        let offset: String?
    }

    private struct SchemaPage: Decodable {
        let tables: [TableSchema]
    }

    private struct RowPage: Decodable {
        struct Entry: Decodable {
            let id: String
            let createdTime: String?
            let fields: [String: Cell]?

            var row: TableRecord {
                TableRecord(id: id, created: createdTime.flatMap(RowPage.date), cells: fields ?? [:])
            }
        }

        let records: [Entry]
        let offset: String?

        static func date(_ text: String) -> Date? { Format.isoDate(text) }
    }
}
