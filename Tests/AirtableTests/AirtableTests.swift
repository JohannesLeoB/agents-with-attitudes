import Assistant
@testable import Calculation
import Foundation
import Hub
import XCTest
@testable import Airtable

private final class Script: @unchecked Sendable {
    private let lock = NSLock()
    private var replies: [(Int, String)]
    private var sent: [URLRequest] = []

    init(_ replies: [(Int, String)]) { self.replies = replies }

    func next(_ request: URLRequest) -> (Int, String) {
        lock.lock(); defer { lock.unlock() }
        sent.append(request)
        return replies.isEmpty ? (200, "{}") : replies.removeFirst()
    }

    var requests: [URLRequest] {
        lock.lock(); defer { lock.unlock() }
        return sent
    }
}

private struct FakeHttp: HttpPort {
    let script: Script

    init(_ replies: [(Int, String)] = []) { script = Script(replies) }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let (status, body) = script.next(request)
        return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }

    func lines(for request: URLRequest) async throws -> (AsyncThrowingStream<String, any Error>, URLResponse) {
        throw AirtableFailure.invalidResponse
    }
}

private struct FakeCredentials: CredentialsPort {
    var value: Credentials? = Credentials(token: "pat", baseID: "appAAAAAAAAAAAAAA")

    func load() throws -> Credentials? { value }
}

private final class FakeRecords: RecordFetchPort, @unchecked Sendable {
    private let lock = NSLock()
    private var tables: [String: [Record]]
    private var failure: AirtableFailure?

    init(_ tables: [String: [Record]] = [:], failure: AirtableFailure? = nil) {
        self.tables = tables
        self.failure = failure
    }

    func fetchRecords(baseID: String, table: String, filterByFormula: String?) async throws -> [Record] {
        try lock.withLock {
            if let failure { throw failure }
            return tables[table] ?? []
        }
    }
}

private func row(_ id: String, _ fields: [String: FieldValue]) -> Record { Record(id: id, fields: fields) }

private let writable = WriteAllowlist(writable: ["appBase": ["Table"]], deletable: ["appBase": ["Table"]])

final class AirtableTests: XCTestCase {
    func testFieldValueDecodesEveryShape() throws {
        let json = #"{"a":"x","b":["p","q"],"c":2.5,"d":true,"e":null,"f":{"k":1}}"#
        let decoded = try JSONDecoder().decode([String: FieldValue].self, from: Data(json.utf8))
        XCTAssertEqual(decoded["a"], .string("x"))
        XCTAssertEqual(decoded["b"], .array(["p", "q"]))
        XCTAssertEqual(decoded["c"], .number(2.5))
        XCTAssertEqual(decoded["d"], .bool(true))
        XCTAssertEqual(decoded["e"], .null)
        XCTAssertEqual(decoded["f"], .null)
        XCTAssertEqual(FieldValue.number(4).anyStringValue, "4")
        XCTAssertEqual(FieldValue.number(4.5).anyStringValue, "4.5")
        XCTAssertNil(FieldValue.array(["a"]).anyStringValue)
        XCTAssertEqual(FieldValue.array(["a"]).firstArrayValue, "a")
        XCTAssertNil(FieldValue.string("a").numberValue)
    }

    func testFetchPagesWithOffsetAndFilter() async throws {
        let http = FakeHttp([
            (200, #"{"records":[{"id":"r1","fields":{"Name":"a"}}],"offset":"next"}"#),
            (200, #"{"records":[{"id":"r2","fields":{"Name":"b"}}]}"#),
        ])
        let client = AirtableClient(credentials: FakeCredentials(), http: http, allowlist: writable)
        let rows = try await client.fetchRecords(baseID: "appBase", table: "Tisch Eins", filterByFormula: "FALSE()")
        XCTAssertEqual(rows.map(\.id), ["r1", "r2"])
        XCTAssertEqual(rows[0].fields["Name"], .string("a"))
        let sent = http.script.requests
        XCTAssertEqual(sent.count, 2)
        XCTAssertEqual(sent[0].httpMethod, "GET")
        XCTAssertEqual(sent[0].value(forHTTPHeaderField: "Authorization"), "Bearer pat")
        XCTAssertNil(sent[0].value(forHTTPHeaderField: "Content-Type"))
        let first = sent[0].url!.absoluteString
        XCTAssertTrue(first.hasPrefix("https://api.airtable.com/v0/appBase/Tisch%20Eins?"))
        XCTAssertTrue(first.contains("pageSize=100"))
        XCTAssertTrue(first.contains("filterByFormula=FALSE()"))
        XCTAssertFalse(first.contains("offset"))
        XCTAssertTrue(sent[1].url!.absoluteString.contains("offset=next"))
    }

    func testWritesOutsideAllowlistNeverReachTheNetwork() async {
        let http = FakeHttp()
        let client = AirtableClient(credentials: FakeCredentials(), http: http, allowlist: WriteAllowlist(writable: ["appBase": ["Table"]]))
        do {
            _ = try await client.createRecord(baseID: "appBase", table: "Other", fields: [:])
            XCTFail("expected failure")
        } catch { XCTAssertEqual(error as? AirtableFailure, .writeNotAllowed(baseID: "appBase", table: "Other")) }
        do {
            try await client.updateRecord(baseID: "appOther", table: "Table", recordID: "r", fields: [:])
            XCTFail("expected failure")
        } catch { XCTAssertEqual(error as? AirtableFailure, .writeNotAllowed(baseID: "appOther", table: "Table")) }
        do {
            try await client.deleteRecord(baseID: "appBase", table: "Table", recordID: "r")
            XCTFail("expected failure")
        } catch { XCTAssertEqual(error as? AirtableFailure, .deleteNotAllowed(baseID: "appBase", table: "Table")) }
        XCTAssertTrue(http.script.requests.isEmpty)
    }

    private let modelRows = [
        row("p1", ["Schl\u{00FC}ssel": .string("fixkosten_sockel"), "Wert": .string("7.000,5")]),
        row("p2", ["Schl\u{00FC}ssel": .string("variabel_pro_korpus"), "Wert": .number(700)]),
        row("p3", ["Schl\u{00FC}ssel": .string("band_low"), "Wert": .string("0,7")]),
        row("p4", ["Schl\u{00FC}ssel": .string(""), "Wert": .number(1)]),
        row("p5", ["Schl\u{00FC}ssel": .string("anfahrt_pro_km")]),
    ]

    func testEstimationParametersMergeOverSeed() async throws {
        let store = EstimationParameterStore(fetch: FakeRecords(["Sch\u{00E4}tzmodell": modelRows]), baseID: "appBase")
        let parameters = try await store.load()
        let seed = CarcassParameters.seed()
        XCTAssertEqual(parameters?.variablePerCarcass, 700)
        XCTAssertEqual(parameters?.bandLow, 0.7)
        XCTAssertEqual(parameters?.travelPerKm, seed.travelPerKm)
        XCTAssertEqual(parameters?.fixedBase, seed.fixedBase)
        let viaPort = await store.parameters()
        XCTAssertEqual(viaPort, parameters)
        XCTAssertEqual(EstimationParameterStore.number(.string("1,5")), 1.5)
        XCTAssertNil(EstimationParameterStore.number(.string("abc")))
        XCTAssertNil(EstimationParameterStore.number(nil))
    }

    func testEstimationParametersFallBackWhenEmptyOrBroken() async {
        let empty = EstimationParameterStore(fetch: FakeRecords(), baseID: "appBase")
        let none = await empty.parameters()
        XCTAssertNil(none)
        let broken = EstimationParameterStore(fetch: FakeRecords(failure: .http(500)), baseID: "appBase")
        let missing = await broken.parameters()
        XCTAssertNil(missing)
        do {
            _ = try await broken.load()
            XCTFail("expected failure")
        } catch { XCTAssertEqual(error as? AirtableFailure, .http(500)) }
    }
}
