import Assistant
import Core
import Foundation
import Hub

public struct AirtableCheck: ConnectionCheckPort {
    static let baseLengths = 15...22
    static let basePrefix = "app"

    private let http: any HttpPort
    private let table: String

    public init(http: any HttpPort, table: String = CompanyValuesStore.valueOrEmpty("airtable.table.projects")) {
        self.http = http
        self.table = table
    }

    public var catalogID: String { "airtable" }

    public func check(_ values: KeyValues) async throws -> String? {
        let base = values["base"]
        guard base.hasPrefix(Self.basePrefix), Self.baseLengths.contains(base.count) else {
            throw KeyFieldFailure(field: "base")
        }
        let held = HeldCredentials(credentials: Credentials(token: values["token"], baseID: base))
        if table.isEmpty {
            do {
                _ = try await TableClient(credentials: held, http: http).whoami()
            } catch let failure as TableFailure {
                throw Self.translate(failure)
            }
            return base
        }
        let client = AirtableClient(credentials: held, http: http)
        do {
            _ = try await client.fetchRecords(baseID: base, table: table, filterByFormula: "FALSE()")
        } catch let failure as AirtableFailure {
            throw Self.translate(failure)
        }
        return base
    }

    static func translate(_ failure: TableFailure) -> any Error {
        switch failure {
        case .denied: StatusFailure(status: 401)
        case .scopeMissing: StatusFailure(status: 403)
        case .notFound: StatusFailure(status: 404)
        case .rateLimited: StatusFailure(status: 429)
        case .http(let code): StatusFailure(status: code)
        case .unreadable, .missingFiles: ShapeFailure()
        case .offline: URLError(.notConnectedToInternet)
        case .notConnected: failure
        }
    }

    static func translate(_ failure: AirtableFailure) -> any Error {
        switch failure {
        case .http(let code), .rejected(let code, _): StatusFailure(status: code)
        case .invalidResponse, .decoding, .unmapped: ShapeFailure()
        default: failure
        }
    }

    private struct HeldCredentials: CredentialsPort {
        let credentials: Credentials

        func load() throws -> Credentials? { credentials }
    }

    private struct StatusFailure: StatusErrorPort {
        let status: Int
    }

    private struct ShapeFailure: ShapeErrorPort {}
}
