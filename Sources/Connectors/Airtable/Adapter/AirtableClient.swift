import Assistant
import Core
import Foundation
import Hub

public struct AirtableClient: RecordFetchPort {
    static let endpoint = "https://api.airtable.com/v0"
    static let pageSize = "100"

    private let credentials: any CredentialsPort
    private let http: any HttpPort
    private let pace: RequestPace

    public init(credentials: any CredentialsPort, http: any HttpPort, pace: RequestPace = .shared) {
        self.credentials = credentials
        self.http = http
        self.pace = pace
    }

    public func fetchRecords(baseID: String, table: String, filterByFormula: String?) async throws -> [Record] {
        var records: [Record] = []
        var offset: String?
        repeat {
            var query = [URLQueryItem(name: "pageSize", value: Self.pageSize)]
            if let offset { query.append(URLQueryItem(name: "offset", value: offset)) }
            if let filterByFormula, filterByFormula.isEmpty == false {
                query.append(URLQueryItem(name: "filterByFormula", value: filterByFormula))
            }
            let data = try await send(baseID: baseID, table: table, query: query)
            guard let page = try? JSONDecoder().decode(Page.self, from: data) else { throw AirtableFailure.decoding }
            records += page.records.map { Record(id: $0.id, fields: $0.fields) }
            offset = page.offset
        } while offset != nil
        return records
    }

    private func send(baseID: String, table: String, query: [URLQueryItem]) async throws -> Data {
        guard let held = try? credentials.load() else { throw AirtableFailure.notConnected }
        let encoded = table.addingPercentEncoding(withAllowedCharacters: CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? table
        guard var components = URLComponents(string: "\(Self.endpoint)/\(baseID)/\(encoded)") else {
            throw AirtableFailure.invalidResponse
        }
        components.queryItems = query
        guard let url = components.url else { throw AirtableFailure.invalidResponse }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(held.token)", forHTTPHeaderField: "Authorization")
        let sent = request
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await pace.run(base: baseID, token: held.token) { try await http.data(for: sent) }
        } catch TableFailure.rateLimited {
            throw AirtableFailure.http(429)
        }
        guard let status = response as? HTTPURLResponse else { throw AirtableFailure.invalidResponse }
        guard (200...299).contains(status.statusCode) else { throw Self.failure(status: status.statusCode, body: data) }
        return data
    }

    static func failure(status: Int, body: Data) -> AirtableFailure {
        if let text = Self.errorMessage(in: body) { return .rejected(status, text) }
        return .http(status)
    }

    private static func errorMessage(in body: Data) -> String? {
        guard let decoded = try? JSONDecoder().decode(ErrorBody.self, from: body) else { return nil }
        if let message = decoded.error?.message, message.isEmpty == false { return message }
        if let type = decoded.error?.type, type.isEmpty == false { return type }
        return nil
    }

    private struct ErrorBody: Decodable {
        struct Inner: Decodable {
            let type: String?
            let message: String?
        }

        let error: Inner?
    }

    private struct Page: Decodable {
        struct Row: Decodable {
            let id: String
            let fields: [String: FieldValue]
        }

        let records: [Row]
        let offset: String?
    }
}
