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
    let headers: [String: String]
    let failure: (any Error)?

    init(_ replies: [(Int, String)] = [], headers: [String: String] = [:], failure: (any Error)? = nil) {
        script = Script(replies)
        self.headers = headers
        self.failure = failure
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let (status, body) = script.next(request)
        if let failure { throw failure }
        return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: headers)!)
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

private final class Beat: @unchecked Sendable {
    private let lock = NSLock()
    private var instant = Date(timeIntervalSince1970: 1_000_000)
    private var slept: [TimeInterval] = []

    var now: Date { lock.withLock { instant } }

    var sleeps: [TimeInterval] { lock.withLock { slept } }

    func sleep(_ seconds: TimeInterval) {
        lock.withLock {
            slept.append(seconds)
            instant = instant.addingTimeInterval(seconds)
        }
    }

    lazy var pace: RequestPace = RequestPace(sleep: { self.sleep($0) }, now: { self.now })
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var seen: [Int] = []

    func add(_ value: Int) { lock.withLock { seen.append(value) } }

    var values: [Int] { lock.withLock { seen } }
}

private func client(_ http: FakeHttp, _ beat: Beat = Beat()) -> TableClient {
    TableClient(credentials: FakeCredentials(), http: http, pace: beat.pace)
}

private let emptyPage = #"{"records":[]}"#

final class TableReaderTests: XCTestCase {
    func testRowsPageWithFieldIDsViewAndSinceFormula() async throws {
        let http = FakeHttp([
            (200, #"{"records":[{"id":"r1","createdTime":"2026-01-02T03:04:05.000Z","fields":{"fldA":"x"}}],"offset":"o1"}"#),
            (200, #"{"records":[{"id":"r2","fields":{"fldA":"y"}}]}"#),
        ])
        let counts = Counter()
        let rows = try await client(http).rows(
            space: "appBase", table: "tblT", view: "viwV", fieldIDs: ["fldA", "fldB"],
            since: Date(timeIntervalSince1970: 0), progress: { counts.add($0) })
        XCTAssertEqual(rows.map(\.id), ["r1", "r2"])
        XCTAssertEqual(rows[0].cells["fldA"], .text("x"))
        XCTAssertNotNil(rows[0].created)
        XCTAssertNil(rows[1].created)
        XCTAssertEqual(counts.values, [1, 2])
        let sent = http.script.requests
        XCTAssertEqual(sent.count, 2)
        let first = sent[0].url!.absoluteString
        XCTAssertTrue(first.hasPrefix("https://api.airtable.com/v0/appBase/tblT?"))
        XCTAssertTrue(first.contains("returnFieldsByFieldId=true"))
        XCTAssertTrue(first.contains("fields%5B%5D=fldA"))
        XCTAssertTrue(first.contains("fields%5B%5D=fldB"))
        XCTAssertTrue(first.contains("view=viwV"))
        XCTAssertTrue(first.contains("IS_AFTER(LAST_MODIFIED_TIME(),'1970-01-01T00:00:00.000Z')"))
        XCTAssertTrue(sent[1].url!.absoluteString.contains("offset=o1"))
    }

    func testLongFieldListGoesThroughListRecords() async throws {
        let http = FakeHttp([(200, emptyPage)])
        let ids = (0..<200).map { "fld\($0)AAAAAAAAAAA" }
        _ = try await client(http).rows(space: "appBase", table: "tblT", fieldIDs: ids)
        let request = http.script.requests[0]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertTrue(request.url!.absoluteString.hasSuffix("/appBase/tblT/listRecords"))
        let body = try JSONSerialization.jsonObject(with: request.httpBody!) as? [String: Any]
        XCTAssertEqual((body?["fields"] as? [String])?.count, 200)
        XCTAssertEqual(body?["returnFieldsByFieldId"] as? Bool, true)
    }

    func testRateLimitBacksOffThenGivesUp() async {
        let beat = Beat()
        let http = FakeHttp([(429, "{}"), (429, "{}"), (429, "{}"), (200, emptyPage)])
        do {
            _ = try await client(http, beat).rows(space: "appBase", table: "tblT")
            XCTFail("expected failure")
        } catch { XCTAssertEqual(error as? TableFailure, .rateLimited(seconds: 30)) }
        XCTAssertEqual(http.script.requests.count, 3)
        XCTAssertGreaterThanOrEqual(beat.sleeps.reduce(0, +), 60)
    }

    func testRateLimitRecoversAndHonoursRetryAfter() async throws {
        let beat = Beat()
        let http = FakeHttp([(429, "{}"), (200, #"{"records":[{"id":"r1","fields":{}}]}"#)], headers: ["Retry-After": "7"])
        let rows = try await client(http, beat).rows(space: "appBase", table: "tblT")
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(http.script.requests.count, 2)
        XCTAssertGreaterThanOrEqual(beat.sleeps.reduce(0, +), 7)
        XCTAssertLessThan(beat.sleeps.reduce(0, +), 30)
    }

    func testRequestsOnOneBaseKeepTheirDistance() async throws {
        let beat = Beat()
        let http = FakeHttp([(200, emptyPage), (200, emptyPage), (200, emptyPage)])
        let reader = client(http, beat)
        for _ in 0..<3 { _ = try await reader.rows(space: "appBase", table: "tblT") }
        XCTAssertEqual(beat.sleeps.count, 2)
        XCTAssertTrue(beat.sleeps.allSatisfy { $0 >= 0.2 })
    }

    func testCatalogFetchSharesThePace() async throws {
        let beat = Beat()
        let http = FakeHttp([(200, emptyPage), (200, emptyPage)])
        let catalog = AirtableClient(credentials: FakeCredentials(), http: http, allowlist: WriteAllowlist(writable: [:]), pace: beat.pace)
        _ = try await catalog.fetchRecords(baseID: "appBase", table: "T")
        _ = try await TableClient(credentials: FakeCredentials(), http: http, pace: beat.pace).rows(space: "appBase", table: "tblT")
        XCTAssertEqual(beat.sleeps.count, 1)
        XCTAssertGreaterThanOrEqual(beat.sleeps[0], 0.2)
    }

    func testCatalogFetchReportsRateLimit() async {
        let http = FakeHttp([(429, "{}"), (429, "{}"), (429, "{}")])
        let catalog = AirtableClient(credentials: FakeCredentials(), http: http, allowlist: WriteAllowlist(writable: [:]), pace: Beat().pace)
        do {
            _ = try await catalog.fetchRecords(baseID: "appBase", table: "T")
            XCTFail("expected failure")
        } catch { XCTAssertEqual(error as? AirtableFailure, .http(429)) }
    }

    func testAttachmentCellsSurviveWithNamesAndUnknownObjectsStayRaw() throws {
        let json = #"""
        {"fldF":[{"id":"attA","url":"https://v5.airtableusercontent.com/a.png","filename":"a b.png","type":"image/png","size":12},
                 {"id":"attB","url":"https://v5.airtableusercontent.com/b.pdf","filename":"b.pdf","type":"application/pdf","size":3}],
         "fldO":{"state":"generated","value":"hi"},
         "fldP":{"id":"usr1","email":"a@b.de","name":"Anna"},
         "fldM":["x",{"k":1}],
         "fldN":null}
        """#
        let cells = try JSONDecoder().decode([String: Cell].self, from: Data(json.utf8))
        guard case .files(let refs) = cells["fldF"] else { return XCTFail("expected files") }
        XCTAssertEqual(refs.count, 2)
        XCTAssertEqual(refs[0].type, "image/png")
        XCTAssertEqual(CellEngine.text(cells["fldF"]!, field: nil), "at_attA_a b.png|at_attB_b.pdf")
        XCTAssertEqual(cells["fldO"], .unreadable(#"{"state":"generated","value":"hi"}"#))
        XCTAssertEqual(CellEngine.text(cells["fldO"]!, field: nil), #"{"state":"generated","value":"hi"}"#)
        XCTAssertEqual(CellEngine.text(cells["fldP"]!, field: nil), "Anna")
        XCTAssertEqual(CellEngine.text(cells["fldM"]!, field: nil), #"x, {"k":1}"#)
        XCTAssertEqual(cells["fldN"], .empty)
    }

    func testDecimalsKeepTheirDigitsAndPrecisionOnlyPads() throws {
        let json = #"{"a":0.1,"b":0.2,"c":0.30000000000000004,"d":1.5,"e":3,"f":1.234}"#
        let cells = try JSONDecoder().decode([String: Cell].self, from: Data(json.utf8))
        XCTAssertEqual(CellEngine.text(cells["a"]!, field: nil), "0.1")
        XCTAssertEqual(CellEngine.text(cells["b"]!, field: nil), "0.2")
        XCTAssertEqual(CellEngine.text(cells["c"]!, field: nil), "0.30000000000000004")
        let money = FieldSchema(id: "f", name: "Preis", type: "currency", precision: 2)
        XCTAssertEqual(CellEngine.text(cells["d"]!, field: money), "1.50")
        XCTAssertEqual(CellEngine.text(cells["e"]!, field: money), "3.00")
        XCTAssertEqual(CellEngine.text(cells["f"]!, field: money), "1.234")
        let plain = FieldSchema(id: "f", name: "Stk", type: "singleLineText", precision: 2)
        XCTAssertEqual(CellEngine.text(cells["d"]!, field: plain), "1.5")
    }

    func testLinkedIDsBecomeNames() throws {
        let cells = try JSONDecoder().decode([String: Cell].self, from: Data(#"{"l":["rec1","rec2","rec3"]}"#.utf8))
        let link = FieldSchema(id: "l", name: "Hersteller", type: "multipleRecordLinks", linkedTable: "tblH")
        let text = CellEngine.text(cells["l"]!, field: link, names: ["rec1": "Hettich", "rec2": "Blum"])
        XCTAssertEqual(text, "Hettich, Blum, rec3")
    }

    func testNamesReadThePrimaryField() async throws {
        let http = FakeHttp([(200, #"{"records":[{"id":"rec1","fields":{"fldP":"Hettich"}},{"id":"rec2","fields":{}}]}"#)])
        let names = try await client(http).names(space: "appBase", table: "tblH", primaryField: "fldP")
        XCTAssertEqual(names, ["rec1": "Hettich"])
        XCTAssertTrue(http.script.requests[0].url!.absoluteString.contains("fields%5B%5D=fldP"))
    }

    func testMetaSchemaAndSpacesDecode() async throws {
        let tables = #"""
        {"tables":[{"id":"tbl1","name":"T","primaryFieldId":"fld1",
          "fields":[{"id":"fld1","name":"Name","type":"singleLineText"},
                    {"id":"fld2","name":"Preis","type":"currency","options":{"precision":2,"symbol":"E"}},
                    {"id":"fld3","name":"Link","type":"multipleRecordLinks","options":{"linkedTableId":"tbl9"}}],
          "views":[{"id":"viw1","name":"Grid","type":"grid"}]}]}
        """#
        let http = FakeHttp([
            (200, #"{"bases":[{"id":"app1","name":"Eins","permissionLevel":"read"}],"offset":"n"}"#),
            (200, #"{"bases":[{"id":"app2","name":"Zwei","permissionLevel":"create"}]}"#),
            (200, tables),
            (200, #"{"id":"usr1","scopes":["data.records:read","schema.bases:read"]}"#),
        ])
        let reader = client(http)
        let spaces = try await reader.spaces()
        XCTAssertEqual(spaces.map(\.id), ["app1", "app2"])
        XCTAssertEqual(spaces[1].permission, "create")
        let schema = try await reader.schema(space: "app1")
        XCTAssertEqual(schema[0].primaryField, "fld1")
        XCTAssertEqual(schema[0].fields[1].precision, 2)
        XCTAssertEqual(schema[0].fields[2].linkedTable, "tbl9")
        XCTAssertEqual(schema[0].views.map(\.name), ["Grid"])
        let who = try await reader.whoami()
        XCTAssertEqual(who.scopes, ["data.records:read", "schema.bases:read"])
        let urls = http.script.requests.map { $0.url!.absoluteString }
        XCTAssertEqual(urls[0], "https://api.airtable.com/v0/meta/bases")
        XCTAssertEqual(urls[1], "https://api.airtable.com/v0/meta/bases?offset=n")
        XCTAssertEqual(urls[2], "https://api.airtable.com/v0/meta/bases/app1/tables")
        XCTAssertEqual(urls[3], "https://api.airtable.com/v0/meta/whoami")
    }

    private func failure(_ http: FakeHttp, meta: Bool) async -> TableFailure? {
        do {
            if meta { _ = try await client(http).schema(space: "appBase") } else { _ = try await client(http).rows(space: "appBase", table: "tblT") }
            return nil
        } catch { return error as? TableFailure }
    }

    func testFailuresAreTranslated() async {
        let permission = #"{"error":{"type":"INVALID_PERMISSIONS_OR_MODEL_NOT_FOUND"}}"#
        let offline = await failure(FakeHttp(failure: URLError(.notConnectedToInternet)), meta: false)
        XCTAssertEqual(offline, .offline)
        let lost = await failure(FakeHttp(failure: URLError(.networkConnectionLost)), meta: false)
        XCTAssertEqual(lost, .offline)
        let timeout = await failure(FakeHttp(failure: URLError(.timedOut)), meta: false)
        XCTAssertEqual(timeout, .offline)
        let scope = await failure(FakeHttp([(403, permission), (403, permission)]), meta: true)
        XCTAssertEqual(scope, .scopeMissing("schema.bases:read"))
        let unknownBase = FakeHttp([(403, permission), (200, #"{"bases":[]}"#)])
        let notFound = await failure(unknownBase, meta: true)
        XCTAssertEqual(notFound, .notFound)
        XCTAssertEqual(unknownBase.script.requests.last?.url?.absoluteString, "https://api.airtable.com/v0/meta/bases")
        let noHost = await failure(FakeHttp(failure: URLError(.cannotFindHost)), meta: false)
        XCTAssertEqual(noHost, .offline)
        let denied = await failure(FakeHttp([(403, permission)]), meta: false)
        XCTAssertEqual(denied, .denied)
        let unauthorized = await failure(FakeHttp([(401, "{}")]), meta: false)
        XCTAssertEqual(unauthorized, .denied)
        let missing = await failure(FakeHttp([(404, "{}")]), meta: false)
        XCTAssertEqual(missing, .notFound)
        let server = await failure(FakeHttp([(500, "{}")]), meta: false)
        XCTAssertEqual(server, .http(500))
        let garbage = await failure(FakeHttp([(200, "nope")]), meta: false)
        XCTAssertEqual(garbage, .unreadable("RowPage"))
    }

    func testNotConnectedWithoutCredentialsNeverTouchesTheNetwork() async {
        let http = FakeHttp()
        let reader = TableClient(credentials: FakeCredentials(value: nil), http: http, pace: Beat().pace)
        do {
            _ = try await reader.spaces()
            XCTFail("expected failure")
        } catch { XCTAssertEqual(error as? TableFailure, .notConnected) }
        XCTAssertTrue(http.script.requests.isEmpty)
    }

    func testDownloadWritesTheFileWithoutTheToken() async throws {
        let http = FakeHttp([(200, "BYTES")])
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("airtable-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let ref = AttachmentRef(id: "attA", url: URL(string: "https://v5.airtableusercontent.com/a.png")!, filename: "a.png")
        let target = folder.appendingPathComponent("Anhang").appendingPathComponent(CellEngine.localName(ref))
        try await client(http).download(ref, to: target)
        XCTAssertEqual(try String(contentsOf: target, encoding: .utf8), "BYTES")
        XCTAssertNil(http.script.requests[0].value(forHTTPHeaderField: "Authorization"))
    }

    func testFailedDownloadsAreNamedAndFetchedOnTheNextTry() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("airtable-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let refs = ["attA", "attB"].map {
            AttachmentRef(id: $0, url: URL(string: "https://v5.airtableusercontent.com/\($0).pdf")!, filename: "at_\($0)_x.pdf")
        }
        let first = FakeHttp([(503, "{}"), (200, "B")])
        do {
            _ = try await client(first).download(refs, into: folder)
            XCTFail("expected failure")
        } catch { XCTAssertEqual(error as? TableFailure, .missingFiles(1)) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("at_attA_x.pdf").path))
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("at_attB_x.pdf"), encoding: .utf8), "B")
        let second = FakeHttp([(200, "A")])
        let found = try await client(second).download(refs, into: folder).found
        XCTAssertEqual(Set(found.keys), ["at_attA_x.pdf", "at_attB_x.pdf"])
        XCTAssertEqual(try String(contentsOf: found["at_attA_x.pdf"]!, encoding: .utf8), "A")
        XCTAssertEqual(second.script.requests.count, 1)
        let offline = FakeHttp(failure: URLError(.notConnectedToInternet))
        do {
            _ = try await client(offline).download([AttachmentRef(id: "attC", url: URL(string: "https://v5.airtableusercontent.com/c")!,
                                                                  filename: "at_attC_c.pdf")], into: folder)
            XCTFail("expected failure")
        } catch { XCTAssertEqual(error as? TableFailure, .offline) }
    }

    func testLastingDownloadFailuresDoNotBlockTheRest() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("airtable-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let refs = ["attA", "attB", "attC"].map {
            AttachmentRef(id: $0, url: URL(string: "https://v5.airtableusercontent.com/\($0).pdf")!, filename: "at_\($0)_x.pdf")
        }
        let http = FakeHttp([(404, "{}"), (410, "{}"), (200, "C")])
        let fetched = try await client(http).download(refs + [AttachmentRef(id: "attD", url: URL(string: "https://v5.airtableusercontent.com/d")!,
                                                                           filename: "../at_attD_x.pdf")], into: folder)
        XCTAssertEqual(Set(fetched.found.keys), ["at_attC_x.pdf"])
        XCTAssertEqual(try String(contentsOf: fetched.found["at_attC_x.pdf"]!, encoding: .utf8), "C")
        XCTAssertEqual(fetched.skipped, ["at_attA_x.pdf", "at_attB_x.pdf", "../at_attD_x.pdf"])
    }

    func testAThrottledAttachmentIsRetriedLaterAndNeverCountsAsSkipped() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("airtable-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let refs = ["attA", "attB"].map {
            AttachmentRef(id: $0, url: URL(string: "https://v5.airtableusercontent.com/\($0).jpg")!, filename: "at_\($0)_x.jpg")
        }
        let throttled = FakeHttp([(200, "A"), (429, "{}")], headers: ["Retry-After": "7"])
        do {
            _ = try await client(throttled).download(refs, into: folder)
            XCTFail("expected failure")
        } catch { XCTAssertEqual(error as? TableFailure, .rateLimited(seconds: 7)) }
        XCTAssertTrue(TableClient.fleeting(.http(429)))
        let calm = FakeHttp([(200, "B")])
        let fetched = try await client(calm).download(refs, into: folder)
        XCTAssertEqual(Set(fetched.found.keys), ["at_attA_x.jpg", "at_attB_x.jpg"])
        XCTAssertTrue(fetched.skipped.isEmpty)
        XCTAssertEqual(calm.script.requests.count, 1)
    }

    func testLongAttachmentNamesStillLand() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("airtable-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = URL(string: "https://v5.airtableusercontent.com/long")!
        let long = String(repeating: "Prüfbericht Wärmepumpe ", count: 20) + ".pdf"
        let decomposed = String(repeating: "Mo\u{308}bel ", count: 60) + "Liste"
        for filename in [long, decomposed] {
            let name = CellEngine.localName(AttachmentRef(id: "attLLLLLLLLLLLLLL", url: url, filename: filename))
            XCTAssertLessThanOrEqual(name.utf8.count, CellEngine.nameBytes)
            XCTAssertTrue(name.hasPrefix("at_attLLLLLLLLLLLLLL_"))
            XCTAssertEqual(name, name.trimmingCharacters(in: .whitespaces))
            let found = try await client(FakeHttp([(200, "PDF")])).download([AttachmentRef(id: "attLLLLLLLLLLLLLL", url: url, filename: name)],
                                                                            into: folder).found
            XCTAssertEqual(try String(contentsOf: found[name]!, encoding: .utf8), "PDF")
        }
        XCTAssertTrue(CellEngine.localName(AttachmentRef(id: "attLLLLLLLLLLLLLL", url: url, filename: long)).hasSuffix(".pdf"))
        let fits = String(repeating: "ä", count: 115) + ".pdf"
        XCTAssertEqual(CellEngine.localName(AttachmentRef(id: "attLLLLLLLLLLLLLL", url: url, filename: fits)), "at_attLLLLLLLLLLLLLL_" + fits)
    }

    func testBarcodeWithoutSymbologyReadsAsText() throws {
        let json = #"{"a":{"text":"4006381333931"},"b":{"text":"4006381333931","type":null},"c":{"text":"12","type":"upce"},"d":{"text":"x","k":1}}"#
        let cells = try JSONDecoder().decode([String: Cell].self, from: Data(json.utf8))
        XCTAssertEqual(cells["a"], .text("4006381333931"))
        XCTAssertEqual(cells["b"], .text("4006381333931"))
        XCTAssertEqual(cells["c"], .text("12"))
        XCTAssertEqual(cells["d"], .unreadable(#"{"k":1,"text":"x"}"#))
    }

    func testLocalNamesSurviveTheFileSeparator() {
        let url = URL(string: "https://v5.airtableusercontent.com/a")!
        let piped = CellEngine.localName(AttachmentRef(id: "att1", url: url, filename: "Schaltplan A|B.pdf"))
        XCTAssertEqual(piped, "at_att1_Schaltplan A_B.pdf")
        let padded = CellEngine.localName(AttachmentRef(id: "att2", url: url, filename: "Blatt.pdf  "))
        XCTAssertEqual(padded, "at_att2_Blatt.pdf")
        let text = CellEngine.text(.files([AttachmentRef(id: "att1", url: url, filename: "Schaltplan A|B.pdf"),
                                           AttachmentRef(id: "att3", url: url, filename: "a/b.png")]), field: nil)
        XCTAssertEqual(text.split(separator: "|").map(String.init), ["at_att1_Schaltplan A_B.pdf", "at_att3_a_b.png"])
    }

    func testConnectionCheckWithoutCompanyTableAsksWhoami() async throws {
        let http = FakeHttp([(200, #"{"id":"usr1","scopes":[]}"#)])
        let check = ConnectionCheck(http: http, table: "")
        let base = try await check.check(KeyValues(values: ["base": "appAAAAAAAAAAAAAA", "token": "pat"]))
        XCTAssertEqual(base, "appAAAAAAAAAAAAAA")
        XCTAssertEqual(http.script.requests[0].url?.absoluteString, "https://api.airtable.com/v0/meta/whoami")
    }
}
