import Calculation
import Core
import Foundation
import Hub
@testable import Storage
import XCTest
@testable import Assistant

private struct KeyText: TextPort {
    func text(_ key: String, _ arguments: [String]) -> String {
        arguments.isEmpty ? key : key + "|" + arguments.joined(separator: "|")
    }
}

private final class Box<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: T
    init(_ value: T) { stored = value }
    var value: T {
        get { lock.lock(); defer { lock.unlock() }; return stored }
        set { lock.lock(); defer { lock.unlock() }; stored = newValue }
    }
}

private struct StubStash: StashStockPort {
    var items = [StockLine(position: 1, name: "Schraube M3", quantity: 40, unit: "Stk", minimum: 50, container: "Box 1", category: "Befestigung"),
                 StockLine(position: 2, name: "Stecker XT60", quantity: 6, unit: "Satz", minimum: 0, container: "Box 2", category: "Elektro")]

    func search(_ query: String, limit: Int) async -> [StockLine] {
        Array(items.filter { $0.name.localizedCaseInsensitiveContains(query) }.prefix(limit))
    }

    func belowMinimum(limit: Int) async -> [StockLine] { Array(items.filter { $0.quantity < $0.minimum }.prefix(limit)) }

    func detail(position: Int) async -> StockDetail? {
        items.first { $0.position == position }.map {
            StockDetail(position: $0.position, name: $0.name, quantity: $0.quantity, unit: $0.unit, minimum: $0.minimum,
                        container: $0.container, category: $0.category, subcategory: "", manufacturer: "", modelType: "",
                        voltageV: nil, currentA: nil, electricalNote: "", dimensions: "", pitchMM: nil, tags: "", extras: [:])
        }
    }

    func links(of position: Int, kind: String?, limit: Int) async -> [StockLink] { [] }
    func reorder(limit: Int) async -> [StockReorder] { [] }
    func reorderFile() async -> String { "" }
    func projects() async -> [StockProject] { [] }
    func plan(project: String) async -> StockPlan { .notFound }
    func show(positions: [Int]) async -> Int { positions.filter { position in items.contains { $0.position == position } }.count }
    func perform(_ change: StockChange) async -> StockChangeOutcome {
        change.position == 99 ? .failed("Pos 99 gibt es nicht.") : .done("ok \(change.kind.rawValue)")
    }
}

private struct MovingStash: StockDetailPort {
    let open: Box<String>
    var flipOnDetail: String?
    var read: Box<String?> = Box(nil)

    func detail(position: Int) async -> StockDetail? {
        if let flipOnDetail { open.value = flipOnDetail }
        return await StubStash().detail(position: position)
    }

    func links(of position: Int, kind: String?, limit: Int) async -> [StockLink] { [] }
    func place() async -> String? { open.value }
    func lastRead() async -> String? { read.value }
}

private let modelListBody = #"{"data":[{"id":"m","display_name":"Modell M","max_tokens":5,"lifecycle":"active"}],"has_more":false}"#

private func modelList(_ request: URLRequest) -> (Data, URLResponse)? {
    guard request.url?.path == "/v1/models" else { return nil }
    return (Data(modelListBody.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
}

private struct FixedModels: ModelPort {
    var list = [ClaudeModel(id: "m", name: "M", maxTokens: 5)]

    func models(apiKey: String, fresh: Bool) async throws -> [ClaudeModel] { list }
}

private final class SequencedHttp: HttpPort, @unchecked Sendable {
    let calls = Box(0)
    private let answers: [(Int, [String: String])]

    init(answers: [(Int, [String: String])]) { self.answers = answers }

    private func next(_ request: URLRequest) -> HTTPURLResponse {
        let (status, headers) = answers[min(calls.value, answers.count - 1)]
        calls.value += 1
        return HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: headers)!
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        (Data(#"{"content":[{"type":"text","text":"hi"}]}"#.utf8), next(request))
    }

    func lines(for request: URLRequest) async throws -> (AsyncThrowingStream<String, any Error>, URLResponse) {
        (AsyncThrowingStream { $0.finish() }, next(request))
    }
}

extension AssistantTests {
    static let target = ModelTarget(id: "m", maxTokens: 5)
}

private struct FakeKeys: KeyPort {
    func claudeKey() async -> ClaudeKey? { ClaudeKey(apiKey: "k", model: "m") }
}

private struct FakeHttp: HttpPort {
    let sent: Box<[URLRequest]>
    let streamLines: [String]

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        if let listed = modelList(request) { return listed }
        sent.value.append(request)
        let body = Data(#"{"content":[{"type":"text","text":"hi"}],"stop_reason":"end_turn"}"#.utf8)
        return (body, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
    }

    func lines(for request: URLRequest) async throws -> (AsyncThrowingStream<String, any Error>, URLResponse) {
        sent.value.append(request)
        let lines = streamLines
        let stream = AsyncThrowingStream<String, any Error> { continuation in
            for line in lines { continuation.yield(line) }
            continuation.finish()
        }
        return (stream, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
    }
}

private struct AnsweringHttp: HttpPort {
    let sent: Box<[URLRequest]>
    let status: Int
    let body: String

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        sent.value.append(request)
        return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }

    func lines(for request: URLRequest) async throws -> (AsyncThrowingStream<String, any Error>, URLResponse) {
        sent.value.append(request)
        return (AsyncThrowingStream { $0.finish() }, HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }
}

private final class ScriptedProvider: ConversationPort, @unchecked Sendable {
    private let state: Box<(replies: [Reply], requests: [ChatRequest])>

    init(_ replies: [Reply]) { state = Box((replies, [])) }

    func respond(_ request: ChatRequest) async throws -> Reply {
        var current = state.value
        current.requests.append(request)
        let reply = current.replies.isEmpty ? Reply(text: "done", toolUses: [], stopReason: nil) : current.replies.removeFirst()
        state.value = current
        return reply
    }

    func stream(_ request: ChatRequest) -> AsyncThrowingStream<StreamPart, any Error> {
        AsyncThrowingStream { $0.finish() }
    }

    var requests: [ChatRequest] { state.value.requests }
    var count: Int { requests.count }
}

private final class FlakyProvider: ConversationPort, @unchecked Sendable {
    private let failures: Box<Int>

    init(failures: Int) { self.failures = Box(failures) }

    func respond(_ request: ChatRequest) async throws -> Reply {
        Reply(text: "ok", toolUses: [], stopReason: nil)
    }

    func stream(_ request: ChatRequest) -> AsyncThrowingStream<StreamPart, any Error> {
        let fail = failures.value > 0
        if fail { failures.value -= 1 }
        return AsyncThrowingStream { continuation in
            if fail {
                continuation.finish(throwing: ClaudeFailure.overloaded)
            } else {
                continuation.yield(.text("Antwort"))
                continuation.finish()
            }
        }
    }
}

private func scratch() -> URL {
    let base = ProcessInfo.processInfo.environment["TMPDIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    return (base ?? FileManager.default.temporaryDirectory).appendingPathComponent(UUID().uuidString, isDirectory: true)
}

private func file(_ name: String, _ text: String, in folder: URL) throws -> URL {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let url = folder.appendingPathComponent(name)
    try Data(text.utf8).write(to: url)
    return url
}

private func stored(_ store: AttachmentStore) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: store.directory.path)) ?? []).sorted()
}

private struct CopyAttachments: AttachmentPort {
    let store: AttachmentStore

    func save(_ url: URL) async throws -> AttachmentRef {
        let data = try Data(contentsOf: url)
        let name = UUID().uuidString + "." + url.pathExtension
        try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
        try data.write(to: store.directory.appendingPathComponent(name))
        return AttachmentRef(fileName: url.lastPathComponent, mimeType: AttachmentStore.mimeType(of: url), byteCount: data.count,
                             relativePath: name, sha256: name)
    }

    func sweep(keeping paths: Set<String>) {
        store.sweep(keeping: paths)
    }
}

private func body(_ request: URLRequest) -> String {
    String(decoding: request.httpBody ?? Data(), as: UTF8.self)
}

private final class FakeAlarm: AlarmPort, @unchecked Sendable {
    let scheduled = Box<[Todo]>([])
    let cancelled = Box<[String]>([])
    func reschedule(_ todo: Todo) async { scheduled.value.append(todo) }
    func cancel(todoID: String) async { cancelled.value.append(todoID) }
}

private struct Stub: MailSearchPort, CalendarPort, DrivePort, GoogleContactsPort, TaskBoardPort, CatalogPort, StockPort,
                     SamplePort, TimeEntryPort, ReceiptPort, ShipmentPort, PdfRenderPort {
    var hasTeamCalendars: Bool { false }
    func search(query: String, limit: Int) async throws -> [MailHit] {
        [MailHit(id: "m1", subject: "Angebot", from: "a@b.de", receivedAt: nil, labels: ["INBOX", "UNREAD"], snippet: "s")]
    }
    func body(messageID: String) async throws -> String { "body" }
    func calendars() async throws -> [CalendarRef] { [] }
    func events(calendarID: String?, query: String?, withinDays: Int) async throws -> [CalendarEntry] { [] }
    func list(folderID: String) async throws -> [DriveEntry] { [] }
    func offers(folderID: String) async throws -> OfferListing { OfferListing() }
    func findFile(named name: String, in folderID: String) async throws -> DriveEntry? { nil }
    func text(of file: DriveEntry) async throws -> String? { nil }
    func search(query: String) async throws -> [GoogleContact] { [] }
    func openTasks(listID: String) async throws -> [TaskItem] {
        listID == "L1" ? [TaskItem(id: "t1", name: "Plan", status: "open", isUrgent: true)] : []
    }
    func members(listID: String) async throws -> [TaskMember] { [] }
    func search(term: String, limit: Int) async -> ArticleSearchState { .empty }
    func current() async -> StockListState { .empty }
    func samples(projectNumber: String) async throws -> SampleListing { SampleListing(samples: []) }
    func report(period: TimePeriod) async -> TimeReport { TimeReport(entries: []) }
    func receipts() async -> [ReceiptEntry] { [] }
    func track(number: String) async throws -> ShipmentStatus { ShipmentStatus(number: number, statusLabel: "x") }
    func render(title: String, rows: [[String]]) async throws -> Data { Data("pdf".utf8) }
}

private final class FakeEstimation:EstimationPort, @unchecked Sendable {
    let overrides = Box<[EstimateOverride]>([])
    func estimate(projectID: String?, text: String, override: EstimateOverride) async throws -> CostEstimate {
        overrides.value.append(override)
        return CostEstimate(
            estimateID: "e1", projectID: projectID ?? "", minNet: 1000, maxNet: 3000, midNet: 2000, confidence: 0.5,
            evidenceCount: 3, costFloor: 0, costFloorRatio: 0, topEvidence: [],
            lines: [EstimateBreakdownLine(label: Notice("calc.exclude.worktop.label"), amountNet: nil, kind: .open)])
    }
}

final class AssistantTests: XCTestCase {
    private func makeTools(database: SQLiteStore, alarm: FakeAlarm = FakeAlarm()) throws -> [any ToolPort] {
        let stub = Stub()
        let notes = NoteStore(database: database, userID: "u")
        let todos = TodoStore(database: database, userID: "u")
        let journal = JournalStore(database: database)
        let projects = ProjectSearchEngine(entries: [ProjectEntry(projectNumber: "2408-01", title: "Haus", driveFolderID: "f")])
        let lists = [ProjectTaskList(projectNumber: "2408-01", title: "Haus", listID: "L1")]
        let knowledge = try XCTUnwrap(StudioKnowledge(data: Data("{}".utf8)))
        let artifacts = ArtifactStore(root: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        return [
            SearchMailTool(mail: stub), ReadMailTool(mail: stub), ProposeMailDraftTool(),
            ListEventsTool(calendar: stub), SuggestEventLinkTool(), ProposeEventTool(),
            ListFolderTool(drive: stub), FindOffersTool(drive: stub, projects: projects), ReadFileTool(drive: stub, projects: projects),
            SearchGoogleContactsTool(contacts: stub), ProposeGoogleContactTool(),
            ListTasksTool(board: stub, lists: lists), ProposeTaskChangeTool(board: stub, lists: lists),
            SearchCatalogTool(catalog: stub), ListStockTool(stock: stub), ProposeCartItemTool(catalog: stub, stock: stub),
            StudioKnowledgeTool(knowledge: knowledge), LookupCustomerTool(customers: CustomerSearchEngine(customers: [])),
            SearchContactsTool(directory: ContactSearchEngine(contacts: [])), ProposeContactTool(directory: ContactSearchEngine(contacts: [])),
            ProposeContactChangeTool(),
            CreateNoteTool(notes: notes), ListNotesTool(notes: notes), UpdateNoteTool(notes: notes), DeleteNoteTool(notes: notes),
            CreateTodoTool(todos: todos, alarm: alarm), ListTodosTool(todos: todos),
            CompleteTodoTool(todos: todos, alarm: alarm), DeleteTodoTool(todos: todos, alarm: alarm),
            JournalTool(journal: journal), CalculationTool(estimation: FakeEstimation()),
            ListProjectsTool(projects: projects), ListSamplesTool(samples: stub), ListTimeEntriesTool(time: stub),
            ListDocumentsTool(receipts: stub), TrackShipmentTool(shipments: stub),
            SearchStockTool(stock: StubStash()), LowStockTool(stock: StubStash()), StockItemTool(stock: StubStash()),
            StockLinksTool(stock: StubStash()), StockCompareTool(stock: StubStash()), StockProjectsTool(stock: StubStash()),
            StockReorderTool(stock: StubStash(), files: StockFileStore(root: scratch())),
            StockPlanTool(stock: StubStash(), files: StockFileStore(root: scratch())),
            ProposeProjectTool(stock: StubStash(), files: StockFileStore(root: scratch())), ShowStockTool(stock: StubStash()), ChangeStockTool(stock: StubStash()),
            ProposeFileTool(artifacts: artifacts, projects: projects, pdf: stub),
        ]
    }

    func testToolInventoryDeclaresAccessAndPrivacy() throws {
        let tools = try makeTools(database: SQLiteStore.inMemory())
        XCTAssertEqual(Set(tools.map(\.name)).count, tools.count)
        let expected: [String: (ToolAccess, PrivacyCategory)] = [
            "search_gmail": (.read, .mail), "read_email": (.read, .mail), "create_draft": (.propose, .mail),
            "list_calendar_events": (.read, .calendar), "suggest_calendar_event": (.propose, .calendar),
            "propose_termin": (.propose, .calendar), "list_drive_folder": (.read, .drive), "find_offers": (.read, .drive),
            "read_drive_file": (.read, .drive), "search_contacts": (.read, .contacts), "create_contact": (.propose, .contacts),
            "list_clickup_tasks": (.read, .clickUp), "propose_clickup_change": (.propose, .clickUp),
            "search_katalog": (.read, .catalogCalculation), "list_lager": (.read, .catalogCalculation),
            "propose_warenkorb": (.propose, .catalogCalculation), "query_studio_knowledge": (.read, .studioKnowledge),
            "lookup_kunde": (.read, .contacts), "lookup_kontakt": (.read, .contacts),
            "create_airtable_kontakt": (.propose, .contacts), "update_airtable_kontakt": (.propose, .contacts),
            "create_note": (.write, .notes), "list_notes": (.read, .notes), "update_note": (.write, .notes),
            "delete_note": (.write, .notes), "create_task": (.write, .tasks), "list_tasks": (.read, .tasks),
            "complete_task": (.write, .tasks), "delete_task": (.write, .tasks), "log_friction_point": (.write, .chat),
            "schaetze_projekt": (.write, .catalogCalculation), "list_projects": (.read, .studioKnowledge),
            "list_bemusterung": (.read, .studioKnowledge), "list_zeiten": (.read, .time), "list_belege": (.read, .drive),
            "verfolge_sendung": (.read, .catalogCalculation), "erzeuge_datei": (.write, .drive),
            "search_stock": (.read, .catalogCalculation), "low_stock": (.read, .catalogCalculation),
            "stock_item": (.read, .catalogCalculation), "stock_links": (.read, .catalogCalculation),
            "stock_compare": (.read, .catalogCalculation), "stock_projects": (.read, .catalogCalculation),
            "stock_reorder": (.read, .catalogCalculation), "stock_plan": (.read, .catalogCalculation),
            "propose_project": (.propose, .catalogCalculation), "show_in_stash": (.read, .catalogCalculation),
            "change_stock": (.propose, .catalogCalculation),
        ]
        for tool in tools {
            guard let (access, privacy) = expected[tool.name] else { continue }
            XCTAssertEqual(tool.access, access, tool.name)
            XCTAssertEqual(tool.privacy, privacy, tool.name)
        }
    }

    func testEveryPrivacyCategoryRemovesItsToolsAndNothingElse() throws {
        let tools = try makeTools(database: SQLiteStore.inMemory())
        for category in PrivacyCategory.allCases {
            let snapshot = PrivacySnapshot(settings: PrivacySettings(disabled: [category]))
            let allowed = ToolAccessEngine.allowed(tools, privacy: snapshot)
            XCTAssertEqual(allowed.count, tools.filter { $0.privacy != category }.count)
            XCTAssertTrue(allowed.allSatisfy { $0.privacy != category })
        }
        let none = ToolAccessEngine.allowed(tools, privacy: PrivacySnapshot(settings: PrivacySettings(disabled: Set(PrivacyCategory.allCases))))
        XCTAssertTrue(none.isEmpty)
    }

    func testUnreadablePrivacyClosesEveryCategory() throws {
        struct Unreadable: PrivacyPort {
            func load() throws -> PrivacySettings { throw CocoaError(.fileReadCorruptFile) }
        }
        let reading = Unreadable().current()
        XCTAssertFalse(reading.readable)
        XCTAssertTrue(PrivacyCategory.allCases.allSatisfy { reading.settings.shares($0) == false })
        let tools = try makeTools(database: SQLiteStore.inMemory())
        XCTAssertTrue(ToolAccessEngine.allowed(tools, privacy: PrivacySnapshot(settings: reading.settings)).isEmpty)
        let stored = PrivacyStore(database: try SQLiteStore.inMemory()).current()
        XCTAssertTrue(stored.readable)
        XCTAssertEqual(stored.settings, PrivacySettings())
    }

    func testTheModelComesFromTheServerListWithoutAFixedName() throws {
        let body = #"{"data":[{"id":"new","display_name":"Neu","max_tokens":64000,"lifecycle":"active"},"#
            + #"{"id":"old","display_name":"Alt","max_tokens":8000,"lifecycle":"deprecated"},{"id":"bare"}],"has_more":false}"#
        let list = try ModelRule.parse(Data(body.utf8))
        XCTAssertEqual(list.map(\.id), ["new", "old", "bare"])
        XCTAssertEqual(list.map(\.name), ["Neu", "Alt", "bare"])
        XCTAssertEqual(list.map(\.active), [true, false, true])
        XCTAssertEqual(ModelRule.standard(in: list)?.id, "new")
        XCTAssertEqual(ModelRule.standard(in: [list[1]])?.id, "old")
        XCTAssertEqual(ModelRule.target(chosen: nil, in: list), ModelTarget(id: "new", maxTokens: 64000))
        XCTAssertEqual(ModelRule.target(chosen: "old", in: list), ModelTarget(id: "old", maxTokens: 8000))
        XCTAssertEqual(ModelRule.target(chosen: "gone", in: list), ModelTarget(id: "new", maxTokens: 64000))
        XCTAssertEqual(ModelRule.target(chosen: "bare", in: list), ModelTarget(id: "bare", maxTokens: 8000))
        XCTAssertNil(ModelRule.target(chosen: nil, in: []))
        XCTAssertThrowsError(try ModelRule.parse(Data("{}".utf8)))
    }

    func testNumericToolInputIsReplayedNotEmptied() async throws {
        let sent = Box<[URLRequest]>([])
        let client = ClaudeClient(keys: FakeKeys(), http: FakeHttp(sent: sent, streamLines: []))
        let input = Data(#"{"korpusanzahl":12,"entfernung_km":2.5,"x":"y"}"#.utf8)
        let messages = [
            Message.text("hi", role: .user),
            Message(role: .assistant, blocks: [.toolUse(id: "1", name: "schaetze_projekt", inputJSON: input)]),
            Message(role: .user, blocks: [.toolResult(toolUseID: "1", summary: "ok", isError: false)]),
        ]
        _ = try await client.respond(ChatRequest(messages: messages, system: "s"))
        let body = String(decoding: try XCTUnwrap(sent.value.first?.httpBody), as: UTF8.self)
        XCTAssertTrue(body.contains(#""korpusanzahl":12"#), body)
        XCTAssertTrue(body.contains(#""entfernung_km":2.5"#), body)
        XCTAssertEqual(sent.value.first?.value(forHTTPHeaderField: "anthropic-version"), "2023-06-01")
    }

    func testStreamingGoesThroughInjectedHttpAndSurfacesErrors() async throws {
        let sent = Box<[URLRequest]>([])
        let good = [
            #"data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"ab"}}"#,
            #"data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"cd"}}"#, "data: [DONE]",
        ]
        let client = ClaudeClient(keys: FakeKeys(), http: FakeHttp(sent: sent, streamLines: good))
        var text = ""
        for try await part in client.stream(ChatRequest(messages: [.text("x", role: .user)], system: "s")) {
            if case .text(let delta) = part { text += delta }
        }
        XCTAssertEqual(text, "abcd")
        XCTAssertEqual(sent.value.count, 1)
        let bad = ClaudeClient(keys: FakeKeys(), http: FakeHttp(sent: sent, streamLines: [#"data: {"type":"error"}"#]))
        do {
            for try await _ in bad.stream(ChatRequest(messages: [.text("x", role: .user)], system: "s")) {}
            XCTFail("expected failure")
        } catch {
            XCTAssertEqual(error as? ClaudeFailure, .streamInterrupted)
        }
    }

    func testRequestsUseTheChosenModelAndItsLimitFromTheList() async throws {
        let sent = Box<[URLRequest]>([])
        let client = ClaudeClient(keys: FakeKeys(), http: FakeHttp(sent: sent, streamLines: []))
        _ = try await client.respond(ChatRequest(messages: [.text("x", role: .user)], system: "s"))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(sent.value.first?.httpBody)) as? [String: Any])
        XCTAssertEqual(object["model"] as? String, "m")
        XCTAssertEqual(object["max_tokens"] as? Int, 5)
        let none = ClaudeClient(keys: FakeKeys(), http: FakeHttp(sent: Box([]), streamLines: []), models: FixedModels(list: []))
        do {
            _ = try await none.respond(ChatRequest(messages: [.text("x", role: .user)], system: "s"))
            XCTFail("no model must fail")
        } catch {
            XCTAssertEqual(error as? ClaudeFailure, .noModel)
        }
    }

    func testOverloadIsTriedOnceMoreAfterTheServersWait() async throws {
        let waited = Box<[Int]>([])
        let busy = SequencedHttp(answers: [(529, ["retry-after": "2"]), (200, [:])])
        let client = ClaudeClient(keys: FakeKeys(), http: busy, models: FixedModels(), wait: { waited.value.append($0) })
        let reply = try await client.respond(ChatRequest(messages: [.text("x", role: .user)], system: "s"))
        XCTAssertEqual(reply.text, "hi")
        XCTAssertEqual(waited.value, [2])
        let twice = SequencedHttp(answers: [(429, ["retry-after": "1"]), (429, ["retry-after": "1"])])
        let limited = ClaudeClient(keys: FakeKeys(), http: twice, models: FixedModels(), wait: { _ in })
        do {
            _ = try await limited.respond(ChatRequest(messages: [.text("x", role: .user)], system: "s"))
            XCTFail("a second limit must fail")
        } catch {
            XCTAssertEqual(error as? ClaudeFailure, .rateLimited(retryAfter: 1))
        }
        XCTAssertEqual(twice.calls.value, 2)
        let silent = SequencedHttp(answers: [(529, [:]), (200, [:])])
        let unnamed = ClaudeClient(keys: FakeKeys(), http: silent, models: FixedModels(), wait: { _ in })
        do {
            _ = try await unnamed.respond(ChatRequest(messages: [.text("x", role: .user)], system: "s"))
            XCTFail("without a named wait there is no second try")
        } catch {
            XCTAssertEqual(error as? ClaudeFailure, .overloaded)
        }
        XCTAssertEqual(silent.calls.value, 1)
    }

    @MainActor
    func testCutOffAndRefusedAnswersAreToldAsSuch() {
        let engine = ConversationEngine(chat: ChatStore(database: try! SQLiteStore.inMemory(), userID: "u"),
                                        provider: ScriptedProvider([]), registry: ToolRegistry(tools: []), text: KeyText())
        XCTAssertEqual(engine.finish("Teil", stop: "max_tokens"), "Teil\n\nassistant.engine.cutOff")
        XCTAssertEqual(engine.finish("", stop: "refusal"), "assistant.engine.refused")
        XCTAssertEqual(engine.finish("Ganz", stop: "end_turn"), "Ganz")
        XCTAssertEqual(engine.finish(" ", stop: nil), "assistant.engine.noAnswer")
        XCTAssertEqual(ClaudeClient.stopReason(from: #"data: {"type":"message_delta","delta":{"stop_reason":"refusal"}}"#), "refusal")
        XCTAssertNil(ClaudeClient.stopReason(from: #"data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"a"}}"#))
    }

    @MainActor
    func testAStreamedRefusalReachesTheChat() async throws {
        let database = try SQLiteStore.inMemory()
        let chat = ChatStore(database: database, userID: "u")
        let client = ClaudeClient(keys: FakeKeys(), http: FakeHttp(sent: Box([]), streamLines: [
            #"data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"Dazu"}}"#,
            #"data: {"type":"message_delta","delta":{"stop_reason":"refusal"}}"#,
        ]))
        let engine = ConversationEngine(chat: chat, provider: client, registry: ToolRegistry(tools: []), text: KeyText())
        await engine.send("Frage", scope: .home, toolsEnabled: false)
        XCTAssertEqual(chat.messages(for: .home).last?.text, "Dazu\n\nassistant.engine.refused")
    }

    func testRequestMarksOnlyLastToolForCaching() throws {
        let client = ClaudeClient(keys: FakeKeys(), http: FakeHttp(sent: Box([]), streamLines: []))
        let tools: [any ToolPort] = [ProposeMailDraftTool(), SuggestEventLinkTool()]
        let definitions = tools.map { ToolDefinition(tool: $0, text: KeyText()) }
        let request = try client.build(ChatRequest(messages: [.text("x", role: .user)], system: "s", tools: definitions),
                                       key: ClaudeKey(apiKey: "k"), target: Self.target, stream: false)
        let body = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        XCTAssertEqual(body.components(separatedBy: "cache_control").count - 1, 2)
        XCTAssertEqual(request.timeoutInterval, 30)
    }

    func testSystemPromptKeepsNoInventedNumbersRuleAndMarker() throws {
        let tools = try makeTools(database: SQLiteStore.inMemory())
        let prompt = Grounding.systemPrompt(Grounding.Input(tools: tools, toolsEnabled: true, hasDriveFocus: true), text: KeyText())
        XCTAssertTrue(prompt.contains("assistant.tool.schaetze_projekt.prompt"))
        XCTAssertTrue(prompt.contains("assistant.tool.schaetze_projekt.prompt.catalog"))
        XCTAssertTrue(prompt.contains("assistant.tool.list_drive_folder.prompt"))
        XCTAssertFalse(prompt.contains("assistant.tool.list_zeiten.prompt"))
        XCTAssertTrue(prompt.contains(Grounding.volatileMarker))
        let blocks = ClaudeClient.systemBlocks(from: prompt)
        XCTAssertEqual(blocks.count, 2)
        XCTAssertNotNil(blocks[0].cacheControl)
        XCTAssertNil(blocks[1].cacheControl)
        let json = try Data(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources/assistant.localizable.json"))
        let text = String(decoding: json, as: UTF8.self)
        XCTAssertTrue(text.contains("erfinde NIEMALS einen Preis"))
        XCTAssertTrue(text.contains("Nenne nie einen Endkunden- oder Verkaufspreis"))
    }

    func testCalculationToolPassesOverridesDeclaresWriteAndCards() async throws {
        let estimation = FakeEstimation()
        let tool = CalculationTool(estimation: estimation)
        let result = await tool.run(ToolInput(json: Data(#"{"beschreibung":"K\#u{FC}che","korpusanzahl":12,"entfernung_km":7.5,"fronten":"lack"}"#.utf8)),
                                    scope: ToolScope(projectID: "P1"))
        XCTAssertFalse(result.isError)
        XCTAssertEqual(estimation.overrides.value.first, EstimateOverride(carcassCount: 12, frontExecution: "lack", distanceKm: 7.5))
        XCTAssertEqual(tool.access, .write)
        XCTAssertEqual(result.cards.count, 2)
        let text = result.render(KeyText())
        XCTAssertTrue(text.contains("assistant.estimate.header|1.000|2.000|3.000|50|3"), text)
        XCTAssertTrue(text.contains("calc.exclude.worktop.label"))
        let missing = await tool.run(ToolInput(), scope: ToolScope())
        XCTAssertTrue(missing.isError)
    }

    func testScopeCannotBeSetByTheModel() async throws {
        let database = try SQLiteStore.inMemory()
        let notes = NoteStore(database: database, userID: "u")
        let tool = CreateNoteTool(notes: notes)
        _ = await tool.run(ToolInput(["text": "hello world", "_projektID": "evil"]), scope: ToolScope())
        let stored = try await notes.all()
        XCTAssertNil(stored.first?.projectID)
    }

    func testStoresRoundTripAndPrivacyIsStoredAsCategories() async throws {
        let database = try SQLiteStore.inMemory()
        let todos = TodoStore(database: database, userID: "u")
        let first = try await todos.create("Zuerst", dueDate: Date(timeIntervalSince1970: 2_000_000_000), projectID: "p", alarmActive: true)
        _ = try await todos.create("Sp\u{E4}ter", dueDate: nil)
        let all = try await todos.all()
        XCTAssertEqual(all.first?.id, first.id)
        let done = try await todos.setDone(matching: String(first.id.prefix(6)))
        XCTAssertEqual(done?.done, true)
        let scoped = try await todos.scoped(to: "other")
        XCTAssertEqual(scoped.count, 1)
        let store = PrivacyStore(database: database)
        XCTAssertEqual(try store.load(), PrivacySettings())
        try store.save(PrivacySettings(disabled: [.mail, .time]))
        XCTAssertEqual(try store.load().disabled, [.mail, .time])
        let journal = JournalStore(database: database)
        try await journal.append(JournalEntry(kind: .missingInfo, text: "t"))
        let entries = try await journal.entries()
        XCTAssertEqual(entries.first?.kind, .missingInfo)
    }

    func testArtifactStoreWritesAtomicallyWithSafeName() throws {
        let artifact = ArtifactStore(root: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let url = try artifact.write(Data("x".utf8), name: "../a..b/c.txt")
        XCTAssertFalse(url.lastPathComponent.contains("/"))
        XCTAssertFalse(url.lastPathComponent.contains(".."))
        XCTAssertEqual(try Data(contentsOf: url), Data("x".utf8))
    }

    func testAlarmDecisionRules() {
        let now = Date(timeIntervalSince1970: 1000)
        let due = Todo(title: "t", dueDate: Date(timeIntervalSince1970: 2000), alarmActive: true)
        XCTAssertTrue(TodoAlarmClient.shouldAlarm(due, enabled: true, now: now))
        XCTAssertFalse(TodoAlarmClient.shouldAlarm(due, enabled: false, now: now))
        var done = due
        done.done = true
        XCTAssertFalse(TodoAlarmClient.shouldAlarm(done, enabled: true, now: now))
        XCTAssertFalse(TodoAlarmClient.shouldAlarm(due, enabled: true, now: Date(timeIntervalSince1970: 3000)))
        XCTAssertFalse(TodoAlarmClient.identifier("x").lowercased().contains("m" + "yk"))
    }

    func testEngineRunsToolWithAlarmAuditAndPersistsTurn() async throws {
        let database = try SQLiteStore.inMemory()
        let alarm = FakeAlarm()
        let tools = try makeTools(database: database, alarm: alarm)
        let call = ToolUse(id: "u1", name: "create_task", inputJSON: Data(#"{"titel":"Anruf","faellig":"2031-01-02"}"#.utf8))
        let provider = ScriptedProvider([
            Reply(text: "", toolUses: [call], stopReason: "tool_use"),
            Reply(text: "Erledigt", toolUses: [], stopReason: "end_turn"),
        ])
        let (chat, log, engine) = await MainActor.run {
            let chat = ChatStore(database: database, userID: "u")
            let log = IntegrationLogStore(database: database)
            let engine = ConversationEngine(chat: chat, provider: provider, registry: ToolRegistry(tools: tools), text: KeyText(), log: log)
            return (chat, log, engine)
        }
        await engine.send("Bitte Aufgabe", scope: .home, context: ConversationContext(focusedProjectID: "2408-01"))
        let outcome: (Message?, [String]) = await MainActor.run {
            (chat.messages(for: .home).last, log.entries.map(\.integrationID))
        }
        XCTAssertEqual(outcome.0?.text, "Erledigt")
        XCTAssertEqual(outcome.0?.status, .complete)
        XCTAssertEqual(outcome.1, ["ASSISTANT_TASKS"])
        XCTAssertEqual(alarm.scheduled.value.count, 1)
        XCTAssertEqual(alarm.scheduled.value.first?.alarmActive, true)
        XCTAssertEqual(alarm.scheduled.value.first?.projectID, "2408-01")
        let offered = provider.requests.first?.tools.map(\.name) ?? []
        XCTAssertTrue(offered.contains("create_task"))
    }

    func testEngineEnforcesPrivacyOnOfferAndOnRun() async throws {
        let database = try SQLiteStore.inMemory()
        let alarm = FakeAlarm()
        let tools = try makeTools(database: database, alarm: alarm)
        let call = ToolUse(id: "u1", name: "create_task", inputJSON: Data(#"{"titel":"x"}"#.utf8))
        let provider = ScriptedProvider([
            Reply(text: "", toolUses: [call], stopReason: "tool_use"),
            Reply(text: "ok", toolUses: [], stopReason: "end_turn"),
        ])
        let chat = await MainActor.run { ChatStore(database: database, userID: "u") }
        let engine = await MainActor.run { ConversationEngine(chat: chat, provider: provider, registry: ToolRegistry(tools: tools), text: KeyText()) }
        let privacy = PrivacySnapshot(settings: PrivacySettings(disabled: [.tasks, .time, .drive]))
        await engine.send("hallo", scope: .home, privacy: privacy)
        let offered = Set(provider.requests.first?.tools.map(\.name) ?? [])
        XCTAssertFalse(offered.contains("create_task"))
        XCTAssertFalse(offered.contains("list_zeiten"))
        XCTAssertFalse(offered.contains("erzeuge_datei"))
        XCTAssertTrue(alarm.scheduled.value.isEmpty)
        let todos = try await TodoStore(database: database, userID: "u").all()
        XCTAssertTrue(todos.isEmpty)
        let denied = await ToolRegistry(tools: tools).run(name: "create_task", inputJSON: Data(), scope: ToolScope(), allowed: [])
        XCTAssertTrue(denied.isError)
    }

    func testEngineAssistantOffMakesNoProviderCall() async throws {
        let database = try SQLiteStore.inMemory()
        let provider = ScriptedProvider([])
        let chat = await MainActor.run { ChatStore(database: database, userID: "u") }
        let engine = await MainActor.run { ConversationEngine(chat: chat, provider: provider, registry: ToolRegistry(tools: []), text: KeyText()) }
        await engine.send("hallo", scope: .home, privacy: PrivacySnapshot(choices: PrivacyChoices(assistantOff: true)))
        XCTAssertEqual(provider.count, 0)
        let last = await MainActor.run { chat.messages(for: .home).last?.text }
        XCTAssertEqual(last, "assistant.engine.assistantOff")
    }

    func testEngineWithholdsUngroundedDraftAndShowsGroundedOne() async throws {
        let database = try SQLiteStore.inMemory()
        let tools: [any ToolPort] = [ProposeMailDraftTool()]
        func run(address: String) async -> [ContentBlock] {
            let args = #"{"betreff":"S","text":"T","an":"\#(address)"}"#
            let provider = ScriptedProvider([
                Reply(text: "", toolUses: [ToolUse(id: "1", name: "create_draft", inputJSON: Data(args.utf8))], stopReason: nil),
                Reply(text: "fertig", toolUses: [], stopReason: nil),
            ])
            let chat = await MainActor.run { ChatStore(database: database, userID: UUID().uuidString) }
            let engine = await MainActor.run { ConversationEngine(chat: chat, provider: provider, registry: ToolRegistry(tools: tools), text: KeyText()) }
            await engine.send("schreib an bekannt@firma.de", scope: .home)
            return await MainActor.run { chat.messages(for: .home).last?.blocks ?? [] }
        }
        let grounded = await run(address: "bekannt@firma.de")
        XCTAssertTrue(grounded.contains { if case .mailDraft = $0 { true } else { false } })
        let ungrounded = await run(address: "erfunden@nirgends.de")
        XCTAssertFalse(ungrounded.contains { if case .mailDraft = $0 { true } else { false } })
        XCTAssertTrue(ungrounded.contains { if case .toolActivity(let label, true) = $0 { label.hasPrefix("assistant.gate.warn") } else { false } })
    }

    func testContentBlockPersistsEveryCardKind() throws {
        let blocks: [ContentBlock] = [
            .text("a"), .toolUse(id: "1", name: "n", inputJSON: Data("{}".utf8)), .calendarLink(url: "u"),
            .mailDraft(MailDraft(subject: "s", body: "b")), .contactDraft(ContactDraft(givenName: "g")),
            .cartDraft(CartDraft(label: "l", articleNumber: "1", source: .stock)),
            .estimate(estimateID: "e", projectID: "p", minNet: 1, maxNet: 2, midNet: 1.5, confidence: 0.4, evidenceCount: 1),
            .driveFiles([DriveLink(id: "d", name: "n", mimeType: "m", subtitle: .make("k", "a"))]), .unreadable,
        ]
        let data = try JSONEncoder().encode(blocks)
        XCTAssertEqual(try JSONDecoder().decode([ContentBlock].self, from: data), blocks)
    }

    func testChatStoreRemoveKeepsOrderAfterReload() async throws {
        let database = try SQLiteStore.inMemory()
        let order: [String] = try await MainActor.run {
            let chat = ChatStore(database: database, userID: "u")
            let messages = ["a", "b", "c", "d"].map { Message.text($0, role: .user) }
            for message in messages { try chat.append(message, to: .home) }
            try chat.remove([messages[1].id], from: .home)
            try chat.append(Message.text("e", role: .user), to: .home)
            let reloaded = ChatStore(database: database, userID: "u")
            try reloaded.loadIfNeeded(.home)
            return reloaded.messages(for: .home).map(\.text)
        }
        XCTAssertEqual(order, ["a", "c", "d", "e"])
    }

    @MainActor
    func testAttachRejectsUnsupportedAndOversizedFilesFromDisk() async throws {
        let database = try SQLiteStore.inMemory()
        let folder = scratch()
        let store = AttachmentStore(root: scratch())
        let big = Attachment(filename: "lang.txt", mimeType: "text/plain",
                             data: Data(String(repeating: "a", count: AttachmentStore.textCharacterLimit + 1).utf8))
        XCTAssertThrowsError(try store.save(big)) { error in
            XCTAssertEqual(error as? AttachmentFailure, .tooLarge("lang.txt"))
        }
        let chat = ChatStore(database: database, userID: "u")
        let engine = ConversationEngine(chat: chat, provider: ScriptedProvider([]), registry: ToolRegistry(tools: []), text: KeyText())
        let state = ChatState(chat: chat, engine: engine, attachments: store, privacy: PrivacyStore(database: database))
        await state.attach([try file("x.bin", "1", in: folder)])
        XCTAssertEqual(state.note, .rejected(.unsupported("x.bin")))
        await state.attach([try file("lang.txt", String(repeating: "a", count: AttachmentStore.textCharacterLimit + 1), in: folder)])
        XCTAssertEqual(state.note, .rejected(.tooLarge("lang.txt")))
        await state.attach([folder.appendingPathComponent("fehlt.txt")])
        XCTAssertEqual(state.note, .rejected(.unreadable("fehlt.txt")))
        XCTAssertTrue(state.pending.isEmpty)
        XCTAssertFalse(state.canSend)
        XCTAssertEqual(stored(store), [])
    }

    @MainActor
    func testChatFilesOffSendsNoFileDataAndDropsThePendingFile() async throws {
        let database = try SQLiteStore.inMemory()
        let store = AttachmentStore(root: scratch())
        let sent = Box<[URLRequest]>([])
        let client = ClaudeClient(keys: FakeKeys(), http: FakeHttp(sent: sent, streamLines: [
            #"data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"ok"}}"#,
        ]), attachments: store)
        let chat = ChatStore(database: database, userID: "u")
        let engine = ConversationEngine(chat: chat, provider: client, registry: ToolRegistry(tools: []), text: KeyText())
        let state = ChatState(chat: chat, engine: engine, attachments: CopyAttachments(store: store), privacy: PrivacyStore(database: database))
        await state.attach([try file("plan.txt", "GEHEIM", in: scratch())])
        XCTAssertEqual(state.pending.map(\.file.fileName), ["plan.txt"])
        state.draft = "Lies das"
        let answered = await state.send(choices: PrivacyChoices(chatFiles: false))
        XCTAssertTrue(answered)
        XCTAssertTrue(state.pending.isEmpty)
        XCTAssertEqual(state.turns.first?.blocks, [.text("Lies das")])
        XCTAssertEqual(sent.value.count, 1)
        XCTAssertFalse(body(try XCTUnwrap(sent.value.first)).contains("GEHEIM"))
        XCTAssertEqual(stored(store), [])

        let ref = try await CopyAttachments(store: store).save(try file("plan.txt", "GEHEIM", in: scratch()))
        let question = Message(role: .user, blocks: [.text("Nochmal"), .document(ref)])
        let retried = try client.build(ChatRequest(messages: [question], system: "s", sharesFiles: false),
                                       key: ClaudeKey(apiKey: "k"), target: Self.target, stream: true)
        XCTAssertFalse(body(retried).contains("GEHEIM"))
        XCTAssertTrue(body(retried).contains("[attachment: plan.txt]"))
        XCTAssertEqual(retried.timeoutInterval, ClaudeClient.plainTimeout)
    }

    func testOnlyTheCurrentQuestionCarriesFileData() async throws {
        let store = AttachmentStore(root: scratch())
        let client = ClaudeClient(keys: FakeKeys(), http: FakeHttp(sent: Box([]), streamLines: []), attachments: store)
        let ref = try await CopyAttachments(store: store).save(try file("plan.txt", "GEHEIM", in: scratch()))
        let question = Message(role: .user, blocks: [.text("Lies"), .document(ref)])
        func request(_ messages: [Message]) throws -> URLRequest {
            try client.build(ChatRequest(messages: messages, system: "s", sharesFiles: true),
                             key: ClaudeKey(apiKey: "k"), target: Self.target, stream: false)
        }
        let current = try request([question])
        XCTAssertTrue(body(current).contains("GEHEIM"))
        XCTAssertEqual(current.timeoutInterval, ClaudeClient.attachmentTimeout)
        let toolRound = try request([
            question,
            Message(role: .assistant, blocks: [.toolUse(id: "1", name: "n", inputJSON: Data("{}".utf8))]),
            Message(role: .user, blocks: [.toolResult(toolUseID: "1", summary: "ok", isError: false)]),
        ])
        XCTAssertTrue(body(toolRound).contains("GEHEIM"))
        let later = try request([question, .text("Gelesen", role: .assistant), .text("Und jetzt?", role: .user)])
        XCTAssertFalse(body(later).contains("GEHEIM"))
        XCTAssertTrue(body(later).contains("[attachment: plan.txt]"))
        XCTAssertEqual(later.timeoutInterval, ClaudeClient.plainTimeout)
    }

    @MainActor
    func testClearedFilesLeaveTheDiskOnlyWhenTheUndoWindowCloses() async throws {
        let database = try SQLiteStore.inMemory()
        let folder = scratch()
        let store = AttachmentStore(root: scratch())
        let chat = ChatStore(database: database, userID: "u")
        let engine = ConversationEngine(chat: chat, provider: FlakyProvider(failures: 0), registry: ToolRegistry(tools: []), text: KeyText())
        let state = ChatState(chat: chat, engine: engine, attachments: CopyAttachments(store: store), privacy: PrivacyStore(database: database))
        await state.attach([try file("a.txt", "eins", in: folder)])
        state.draft = "Lies"
        let answered = await state.send(choices: PrivacyChoices())
        XCTAssertTrue(answered)
        XCTAssertEqual(stored(store).count, 1)
        await state.attach([try file("b.txt", "zwei", in: folder)])
        XCTAssertEqual(stored(store).count, 2)
        state.clear()
        XCTAssertTrue(state.pending.isEmpty)
        XCTAssertEqual(stored(store).count, 2)
        state.undo()
        XCTAssertEqual(state.turns.map(\.kind), [.user, .assistant])
        XCTAssertEqual(state.turns.first?.blocks, [.file("a.txt"), .text("Lies")])
        XCTAssertEqual(stored(store).count, 1)
        state.clear()
        state.dismiss()
        XCTAssertTrue(state.turns.isEmpty)
        XCTAssertEqual(stored(store), [])
    }

    @MainActor
    func testUndoAfterANewMessageKeepsTheNewThread() async throws {
        let database = try SQLiteStore.inMemory()
        let chat = ChatStore(database: database, userID: "u")
        let engine = ConversationEngine(chat: chat, provider: FlakyProvider(failures: 0), registry: ToolRegistry(tools: []), text: KeyText())
        let state = ChatState(chat: chat, engine: engine, attachments: AttachmentStore(root: scratch()), privacy: PrivacyStore(database: database))
        state.draft = "alt"
        _ = await state.send(choices: PrivacyChoices())
        state.clear()
        XCTAssertEqual(state.note, .cleared)
        state.draft = "neu"
        _ = await state.send(choices: PrivacyChoices())
        XCTAssertNil(state.note)
        state.undo()
        let texts = chat.messages(for: .home).map(\.text)
        XCTAssertEqual(texts, ["neu", "Antwort"])
        let reloaded = ChatStore(database: database, userID: "u")
        try reloaded.loadIfNeeded(.home)
        XCTAssertEqual(reloaded.messages(for: .home).map(\.text), ["neu", "Antwort"])
    }

    func testEngineStopsAtTheToolRoundLimit() async throws {
        let database = try SQLiteStore.inMemory()
        let tools: [any ToolPort] = [SearchMailTool(mail: Stub())]
        let limit = await MainActor.run { ConversationEngine.maxToolRounds }
        let replies = (0...limit).map { round in
            Reply(text: "", toolUses: [ToolUse(id: "u\(round)", name: "search_gmail", inputJSON: Data(#"{"query":"q\#(round)"}"#.utf8))],
                  stopReason: "tool_use")
        }
        let provider = ScriptedProvider(replies)
        let chat = await MainActor.run { ChatStore(database: database, userID: "u") }
        let engine = await MainActor.run { ConversationEngine(chat: chat, provider: provider, registry: ToolRegistry(tools: tools), text: KeyText()) }
        await engine.send("hallo", scope: .home)
        XCTAssertEqual(provider.count, limit)
        let last = await MainActor.run { chat.messages(for: .home).last?.text }
        XCTAssertEqual(last, "assistant.engine.tooManySteps")
    }

    func testAnEmptySystemPromptSendsNoSystemBlockAtAll() throws {
        XCTAssertTrue(ClaudeClient.systemBlocks(from: "").isEmpty)
        XCTAssertTrue(ClaudeClient.systemBlocks(from: " \n").isEmpty)
        XCTAssertEqual(ClaudeClient.systemBlocks(from: Grounding.volatileMarker + "b").map(\.text), ["b"])
        let client = ClaudeClient(keys: FakeKeys(), http: FakeHttp(sent: Box([]), streamLines: []))
        let request = ChatRequest(messages: [Message.text(".", role: .user)], system: "")
        let body = try XCTUnwrap(client.build(request, key: ClaudeKey(apiKey: "k", model: "m"), target: Self.target, stream: false).httpBody)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertNil(object["system"])
    }

    func testTheKeyIsCheckedByReadingTheModelListAndTheReasonComesAlong() async throws {
        let refusal = #"{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}"#
        let sent = Box<[URLRequest]>([])
        let check = ClaudeCheck(models: ServerModels(http: AnsweringHttp(sent: sent, status: 401, body: refusal)))
        do {
            _ = try await check.check(KeyValues(values: ["key": "k"]))
            XCTFail("a refused key must throw")
        } catch let failure as any StatusErrorPort {
            XCTAssertEqual(failure.status, 401)
            XCTAssertEqual(failure.reason, "invalid x-api-key")
        }
        XCTAssertEqual(sent.value.first?.url?.path, "/v1/models")
        XCTAssertEqual(sent.value.first?.value(forHTTPHeaderField: "x-api-key"), "k")
        XCTAssertNil(sent.value.first?.httpBody)
        XCTAssertNil(ModelRule.reason(in: Data("<html>".utf8)))
        let accepted = ClaudeCheck(models: ServerModels(http: AnsweringHttp(sent: Box([]), status: 200, body: modelListBody)))
        let account = try await accepted.check(KeyValues(values: ["key": "k"]))
        XCTAssertNil(account)
        let empty = ClaudeCheck(models: ServerModels(http: AnsweringHttp(sent: Box([]), status: 200, body: #"{"data":[]}"#)))
        do {
            _ = try await empty.check(KeyValues(values: ["key": "k"]))
            XCTFail("an empty list must not pass")
        } catch {
            XCTAssertTrue(error is any ShapeErrorPort)
        }
    }

    func testTheAssistantReadsTheStash() async throws {
        let scope = ToolScope()
        let found = await SearchStockTool(stock: StubStash()).run(ToolInput(["query": "schraube"]), scope: scope).render(KeyText())
        XCTAssertTrue(found.contains("#1 Schraube M3: 40 Stk (min. 50), Box 1"), found)
        XCTAssertFalse(found.contains("XT60"), found)
        let low = await LowStockTool(stock: StubStash()).run(ToolInput(), scope: scope).render(KeyText())
        XCTAssertTrue(low.contains("Schraube M3") && !low.contains("XT60"), low)
        let item = await StockItemTool(stock: StubStash()).run(ToolInput(["position": "2"]), scope: scope).render(KeyText())
        XCTAssertTrue(item.contains("#2 Stecker XT60: 6 Satz"), item)
        let many = StubStash(items: (1...300).map { StockLine(position: $0, name: "Teil \($0)", quantity: 1, unit: "Stk", minimum: 0,
                                                                  container: "", category: "") })
        let all = await SearchStockTool(stock: many).run(ToolInput(["query": "teil"]), scope: scope).render(KeyText())
        XCTAssertTrue(all.contains("#300 Teil 300"), "the search lists every match, not a first slice")
        XCTAssertEqual(ShowStockTool.positions(in: "#3, IN-004 und 36, 3"), [3, 4, 36])
        let shown = await ShowStockTool(stock: StubStash()).run(ToolInput(["positions": "1, 2, 99"]), scope: scope).render(KeyText())
        XCTAssertEqual(shown, "assistant.stock.show.done|2")
        let none = await ShowStockTool(stock: StubStash()).run(ToolInput(["positions": "99"]), scope: scope).render(KeyText())
        XCTAssertEqual(none, "assistant.stock.show.none")
        let cleared = await ShowStockTool(stock: StubStash()).run(ToolInput(["positions": ""]), scope: scope).render(KeyText())
        XCTAssertEqual(cleared, "assistant.stock.show.cleared")
    }

    func testTheAssistantProposesStashChangesAsCardsToConfirm() async throws {
        let tool = ChangeStockTool(stock: StubStash())
        let scope = ToolScope()
        let basket = await tool.run(ToolInput(["aktion": "korb", "position": "2", "menge": "3", "ziel": "LED"]), scope: scope)
        guard case .stockChange(let change)? = basket.cards.first else { return XCTFail("a basket change is a card") }
        XCTAssertEqual(change.state, .pending)
        XCTAssertEqual(change.kind, .basket)
        XCTAssertTrue(change.title.contains("#2 Stecker XT60") && change.title.contains("LED"), change.title)
        let unknown = await tool.run(ToolInput(["aktion": "fliegen", "position": "1"]), scope: scope)
        let countless = await tool.run(ToolInput(["aktion": "buchen", "position": "1"]), scope: scope)
        let nameless = await tool.run(ToolInput(["aktion": "anlegen", "felder": "container=Box 3"]), scope: scope)
        XCTAssertTrue(unknown.isError && countless.isError && nameless.isError)
        let created = await tool.run(ToolInput(["aktion": "anlegen", "felder": "name=LED-Leiste; einheit=Stk"]), scope: scope)
        guard case .stockChange(let fresh)? = created.cards.first else { return XCTFail("create is a card") }
        XCTAssertEqual(fresh.fields, ["name": "LED-Leiste", "einheit": "Stk"])
    }

    func testAStashChangeStaysBoundToTheAreaWhereItWasProposed() async throws {
        let open = Box("diy/main")
        let scope = ToolScope()
        let proposed = await ChangeStockTool(stock: MovingStash(open: open)).run(ToolInput(["aktion": "loeschen", "position": "1"]), scope: scope)
        guard case .stockChange(let change)? = proposed.cards.first else { return XCTFail("delete is a card") }
        XCTAssertEqual(change.place, "diy/main")
        open.value = "werk/main"
        XCTAssertFalse(change.fits(open.value, lastRead: nil))
        XCTAssertFalse(change.fits(open.value, lastRead: open.value))
        XCTAssertTrue(change.fits("diy/main", lastRead: "werk/main"))
        let stored = try JSONDecoder().decode(StockChange.self, from: JSONEncoder().encode(change))
        XCTAssertFalse(stored.fits("werk/main", lastRead: "werk/main"))
        let moved = await ChangeStockTool(stock: MovingStash(open: Box("diy/main"), flipOnDetail: "werk/main"))
            .run(ToolInput(["aktion": "buchen", "position": "1", "menge": "2"]), scope: scope)
        XCTAssertTrue(moved.isError && moved.cards.isEmpty)
        XCTAssertEqual(moved.render(KeyText()), "assistant.stock.change.moved")
        let between = MovingStash(open: Box("werk/main"), read: Box("diy/main"))
        let elsewhere = await ChangeStockTool(stock: between).run(ToolInput(["aktion": "buchen", "position": "1", "menge": "-10"]), scope: scope)
        XCTAssertTrue(elsewhere.isError && elsewhere.cards.isEmpty)
        XCTAssertEqual(elsewhere.render(KeyText()), "assistant.stock.change.elsewhere")
        between.read.value = "werk/main"
        let looked = await ChangeStockTool(stock: between).run(ToolInput(["aktion": "loeschen", "position": "1"]), scope: scope)
        guard case .stockChange(let here)? = looked.cards.first else { return XCTFail("a change after looking again is a card") }
        XCTAssertEqual(here.place, "werk/main")
        var legacy = try JSONSerialization.jsonObject(with: JSONEncoder().encode(change)) as? [String: Any] ?? [:]
        legacy["place"] = nil
        let old = try JSONDecoder().decode(StockChange.self, from: JSONSerialization.data(withJSONObject: legacy))
        XCTAssertNil(old.place)
        XCTAssertFalse(old.fits("werk/main", lastRead: "diy/main"))
        XCTAssertTrue(old.fits("werk/main", lastRead: nil))
    }

    @MainActor
    func testConfirmingACardCarriesItOutAndCancellingLeavesItUndone() async throws {
        let database = try SQLiteStore.inMemory()
        let store = AttachmentStore(root: scratch())
        let chat = ChatStore(database: database, userID: "u")
        let engine = ConversationEngine(chat: chat, provider: ScriptedProvider([]), registry: ToolRegistry(tools: []), text: KeyText())
        let state = ChatState(chat: chat, engine: engine, attachments: CopyAttachments(store: store),
                              privacy: PrivacyStore(database: database), stock: StubStash())
        let book = StockChange(kind: .book, position: 1, amount: -1, target: "", fields: [:], title: "#1: Bestand -1")
        let gone = StockChange(kind: .delete, position: 99, amount: nil, target: "", fields: [:], title: "#99: loeschen")
        let keep = StockChange(kind: .delete, position: 2, amount: nil, target: "", fields: [:], title: "#2: loeschen")
        try chat.append(Message(role: .assistant, blocks: [.stockChange(book), .stockChange(gone), .stockChange(keep)]), to: .home)
        await state.confirm(book)
        await state.confirm(gone)
        state.revise(keep)
        let held = chat.messages(for: .home).last?.blocks.compactMap { block -> StockChange? in
            if case .stockChange(let change) = block { return change } else { return nil }
        } ?? []
        XCTAssertEqual(held.map(\.state), [.done, .failed, .cancelled])
        XCTAssertEqual(held.first?.outcome, "ok buchen")
        XCTAssertEqual(held[1].outcome, "Pos 99 gibt es nicht.")
        XCTAssertTrue(state.draft.hasPrefix("#2: loeschen"), state.draft)
    }
}

private struct UsageKeys: KeyPort {
    func claudeKey() async -> ClaudeKey? { ClaudeKey(apiKey: "k", model: "m") }
}

private struct UsageHttp: HttpPort {
    let body: String
    let streamLines: [String]

    private func ok(_ request: URLRequest) -> URLResponse {
        HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) { modelList(request) ?? (Data(body.utf8), ok(request)) }

    func lines(for request: URLRequest) async throws -> (AsyncThrowingStream<String, any Error>, URLResponse) {
        let lines = streamLines
        let stream = AsyncThrowingStream<String, any Error> { continuation in
            for line in lines { continuation.yield(line) }
            continuation.finish()
        }
        return (stream, ok(request))
    }
}

extension AssistantTests {
    private func usageRequest() -> ChatRequest { ChatRequest(messages: [.text("x", role: .user)], system: "s") }

    func testStreamedAnswerBooksStartAndEndCounts() async throws {
        let store = ClaudeUsageStore(database: try SQLiteStore.inMemory())
        let lines = [
            #"data: {"type":"message_start","message":{"usage":{"input_tokens":70,"output_tokens":1,"cache_read_input_tokens":10,"cache_creation_input_tokens":5}}}"#,
            #"data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"ab"}}"#,
            #"data: {"type":"message_delta","usage":{"output_tokens":25}}"#,
        ]
        let client = ClaudeClient(keys: UsageKeys(), http: UsageHttp(body: "", streamLines: lines), usage: store)
        for try await _ in client.stream(usageRequest()) {}
        let totals = store.totals(from: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(totals.input, 85)
        XCTAssertEqual(totals.output, 25)
        XCTAssertEqual(totals.calls, 1)
    }

    func testTotalsStartAtTheGivenDayAndResetEmptiesTheCounter() throws {
        let store = ClaudeUsageStore(database: try SQLiteStore.inMemory())
        let old = Date(timeIntervalSince1970: 86_400 * 10)
        let recent = Date(timeIntervalSince1970: 86_400 * 40)
        store.book(TokenUsage(input: 1000, output: 500, cacheRead: 0, cacheWrite: 0), model: "a", at: old)
        store.book(TokenUsage(input: 20, output: 10, cacheRead: 0, cacheWrite: 0), model: "b", at: recent)
        let month = store.totals(from: Date(timeIntervalSince1970: 86_400 * 30))
        XCTAssertEqual(month.input, 20)
        XCTAssertEqual(month.output, 10)
        XCTAssertEqual(month.since, Date(timeIntervalSince1970: 86_400 * 40))
        store.reset()
        XCTAssertEqual(store.totals(from: Date(timeIntervalSince1970: 0)), UsageTotals())
    }

    func testEstimateNeedsBothPricesAndRoundsToHalfEuro() {
        let totals = UsageTotals(input: 1_200_000, output: 310_000, calls: 3)
        XCTAssertEqual(UsageEngine.estimate(totals, input: "3,00", output: "15,00"), 8.5)
        XCTAssertNil(UsageEngine.estimate(totals, input: "3,00", output: ""))
        XCTAssertNil(UsageEngine.estimate(totals, input: "0", output: "15"))
        XCTAssertEqual(UsageEngine.price(" 2.5 "), 2.5)
    }
}

private final class PackStub: PackPort, @unchecked Sendable {
    let reads = Box(0)
    let asked = Box<[(String?, String?)]>([])
    let knowledgeValue: ActiveKnowledge?
    let outcome: HandoutOutcome

    init(knowledge: ActiveKnowledge? = nil, outcome: HandoutOutcome = .noPack(installed: [])) {
        self.knowledgeValue = knowledge
        self.outcome = outcome
    }

    func knowledge() async -> ActiveKnowledge? {
        reads.value += 1
        return knowledgeValue
    }

    func handout(pack: String?, vehicle: String?) async -> HandoutOutcome {
        asked.value.append((pack, vehicle))
        return outcome
    }
}

private final class RecordingProvider: ConversationPort, @unchecked Sendable {
    private let state: Box<(replies: [Reply], requests: [ChatRequest])>

    init(_ replies: [Reply] = []) { state = Box((replies, [])) }

    func respond(_ request: ChatRequest) async throws -> Reply {
        var current = state.value
        current.requests.append(request)
        let reply = current.replies.isEmpty ? Reply(text: "fertig", toolUses: [], stopReason: nil) : current.replies.removeFirst()
        state.value = current
        return reply
    }

    func stream(_ request: ChatRequest) -> AsyncThrowingStream<StreamPart, any Error> {
        state.value.requests.append(request)
        return AsyncThrowingStream { continuation in
            continuation.yield(.text("ok"))
            continuation.finish()
        }
    }

    var requests: [ChatRequest] { state.value.requests }
}

extension AssistantTests {
    static let packSecret = "WISSEN-AUS-DEM-PACK: Ausschnitte nach jedem Durchgang speichern."
    static let packInstruction = "## Auftragskennung (von alfa_os)\nauftrag: A-20261117-K7QX\nGANZE-ANLEITUNG"

    static let packKnowledge = ActiveKnowledge(dataset: "Lager", packs: [
        PackKnowledge(pack: "einlesen-aus-fotos", title: "Einlesen aus Fotos", version: "2", text: packSecret),
    ])

    static let handout = Handout(pack: "einlesen-aus-fotos", version: "2", vehicle: nil, order: "A-20261117-K7QX",
                                 target: "Lager", title: "Einlesen aus Fotos", text: packInstruction)

    func testPackKnowledgeStandsInTheCachedPartOnlyWhenGiven() {
        let without = Grounding.systemPrompt(Grounding.Input(), text: KeyText())
        XCTAssertFalse(without.contains("assistant.prompt.pack.header"))

        let with = Grounding.systemPrompt(Grounding.Input(knowledge: Self.packKnowledge), text: KeyText())
        let stable = with.components(separatedBy: Grounding.volatileMarker)[0]
        XCTAssertTrue(stable.contains("assistant.prompt.pack.header|Lager|Einlesen aus Fotos|2"))
        XCTAssertTrue(stable.contains(Self.packSecret))
        XCTAssertTrue(stable.contains("assistant.prompt.pack.end|Einlesen aus Fotos"))
        XCTAssertFalse(stable.contains("assistant.prompt.pack.cut"))

        let empty = ActiveKnowledge(dataset: "Lager", packs: [PackKnowledge(pack: "p", title: "Leer", version: "1", text: "  \n")])
        XCTAssertFalse(Grounding.systemPrompt(Grounding.Input(knowledge: empty), text: KeyText()).contains("assistant.prompt.pack.header"))
    }

    func testOverlongPackKnowledgeIsCutWithAMarker() {
        let long = String(repeating: "a", count: Grounding.knowledgeLimit) + "UEBERHANG"
        let knowledge = ActiveKnowledge(dataset: "Lager", packs: [PackKnowledge(pack: "p", title: "Lang", version: "1", text: long)])
        let prompt = Grounding.systemPrompt(Grounding.Input(knowledge: knowledge), text: KeyText())
        XCTAssertFalse(prompt.contains("UEBERHANG"))
        XCTAssertTrue(prompt.contains(String(repeating: "a", count: Grounding.knowledgeLimit)))
        XCTAssertTrue(prompt.contains("assistant.prompt.pack.cut|Lang"))
    }

    @MainActor
    func testTheEngineDropsPackKnowledgeWhenTheCategoryIsOff() async throws {
        let database = try SQLiteStore.inMemory()
        let provider = RecordingProvider()
        let engine = ConversationEngine(chat: ChatStore(database: database, userID: "u"), provider: provider,
                                        registry: ToolRegistry(tools: []), text: KeyText())
        let context = ConversationContext(knowledge: Self.packKnowledge)
        await engine.send("hallo", scope: .home, context: context)
        await engine.send("nochmal", scope: .home, context: context,
                          privacy: PrivacySnapshot(settings: PrivacySettings(disabled: [.catalogCalculation])))
        XCTAssertEqual(provider.requests.count, 2)
        XCTAssertTrue(provider.requests[0].system.contains(Self.packSecret))
        XCTAssertFalse(provider.requests[1].system.contains(Self.packSecret))
    }

    @MainActor
    func testTheChatReadsPackKnowledgeOnlyWhenTheCategoryIsShared() async throws {
        let database = try SQLiteStore.inMemory()
        let provider = RecordingProvider()
        let chat = ChatStore(database: database, userID: "u")
        let engine = ConversationEngine(chat: chat, provider: provider, registry: ToolRegistry(tools: []), text: KeyText())
        let packs = PackStub(knowledge: Self.packKnowledge)
        let privacy = PrivacyStore(database: database)
        let state = ChatState(chat: chat, engine: engine, attachments: CopyAttachments(store: AttachmentStore(root: scratch())),
                              privacy: privacy, packs: packs)

        state.draft = "Wie lese ich ein?"
        _ = await state.send(choices: PrivacyChoices())
        XCTAssertEqual(packs.reads.value, 1)
        XCTAssertTrue(provider.requests.last?.system.contains(Self.packSecret) ?? false)

        try privacy.save(PrivacySettings(disabled: [.catalogCalculation]))
        state.draft = "Und jetzt?"
        _ = await state.send(choices: PrivacyChoices())
        XCTAssertEqual(packs.reads.value, 1)
        XCTAssertEqual(provider.requests.count, 2)
        XCTAssertFalse(provider.requests.last?.system.contains(Self.packSecret) ?? true)
    }

    func testThePackToolHandsTheTextToACardAndTellsTheModelOnlyASummary() async {
        let packs = PackStub(outcome: .ready(Self.handout, vehicles: ["gemini", "claude"]))
        let tool = PackHandoutTool(packs: packs)
        XCTAssertEqual(tool.name, "pack_instruction")
        XCTAssertEqual(tool.access, .read)
        XCTAssertEqual(tool.privacy, .catalogCalculation)

        let result = await tool.run(ToolInput(["pack": "einlesen-aus-fotos"]), scope: ToolScope())
        XCTAssertFalse(result.isError)
        XCTAssertEqual(result.cards, [.handout(Self.handout)])
        let summary = result.render(KeyText())
        XCTAssertFalse(summary.contains("GANZE-ANLEITUNG"))
        XCTAssertTrue(summary.contains("A-20261117-K7QX"))
        XCTAssertTrue(summary.contains("assistant.pack.handout.vehicles|gemini, claude"))
        XCTAssertEqual(packs.asked.value.first?.0, "einlesen-aus-fotos")
        XCTAssertNil(packs.asked.value.first?.1)

        let named = await tool.run(ToolInput(["werkzeug": "gemini"]), scope: ToolScope())
        XCTAssertFalse(named.render(KeyText()).contains("assistant.pack.handout.vehicles"))
        XCTAssertEqual(packs.asked.value.last?.1, "gemini")

        let missing = await PackHandoutTool(packs: PackStub(outcome: .unknownVehicle("chatgpt", vehicles: ["gemini"])))
            .run(ToolInput(["werkzeug": "chatgpt"]), scope: ToolScope())
        XCTAssertTrue(missing.cards.isEmpty)
        XCTAssertEqual(missing.render(KeyText()), "assistant.pack.handout.unknownVehicle|chatgpt|gemini")

        let none = await PackHandoutTool(packs: PackStub()).run(ToolInput(), scope: ToolScope())
        XCTAssertEqual(none.render(KeyText()), "assistant.pack.handout.noneInstalled")
        XCTAssertTrue(none.cards.isEmpty)
    }

    @MainActor
    func testTheHandoutIsKeptInTheChatButNeverSentBackToTheModel() async throws {
        let database = try SQLiteStore.inMemory()
        let call = ToolUse(id: "t1", name: "pack_instruction", inputJSON: Data(#"{"werkzeug":"gemini"}"#.utf8))
        let provider = RecordingProvider([
            Reply(text: "", toolUses: [call], stopReason: "tool_use"),
            Reply(text: "Die Anleitung liegt als Karte bereit.", toolUses: [], stopReason: "end_turn"),
        ])
        let chat = ChatStore(database: database, userID: "u")
        let tool = PackHandoutTool(packs: PackStub(outcome: .ready(Self.handout, vehicles: ["gemini"])))
        let engine = ConversationEngine(chat: chat, provider: provider, registry: ToolRegistry(tools: [tool]), text: KeyText())
        await engine.send("Gib mir die Anleitung für Gemini", scope: .home)

        let followUp = try XCTUnwrap(provider.requests.last)
        let toolResults = followUp.messages.flatMap(\.blocks).compactMap { block -> String? in
            if case .toolResult(_, let summary, _) = block { summary } else { nil }
        }
        XCTAssertEqual(toolResults.count, 1)
        XCTAssertFalse(toolResults[0].contains("GANZE-ANLEITUNG"))

        let stored = try XCTUnwrap(chat.messages(for: .home).last)
        XCTAssertTrue(stored.blocks.contains(.handout(Self.handout)))
        XCTAssertTrue(ThreadEngine.turn(stored).blocks.contains(.handout(Self.handout)))

        let client = ClaudeClient(keys: FakeKeys(), http: FakeHttp(sent: Box([]), streamLines: []))
        let wired = client.wire(stored, withAttachmentData: false)
        let body = String(decoding: try JSONEncoder().encode(wired), as: UTF8.self)
        XCTAssertFalse(body.contains("GANZE-ANLEITUNG"))

        let reloaded = ChatStore(database: database, userID: "u")
        try reloaded.loadIfNeeded(.home)
        XCTAssertTrue(reloaded.messages(for: .home).last?.blocks.contains(.handout(Self.handout)) ?? false)
    }

    func testAHandoutCardSurvivesStorage() throws {
        let blocks: [ContentBlock] = [.text("a"), .handout(Self.handout)]
        let data = try JSONEncoder().encode(blocks)
        XCTAssertEqual(try JSONDecoder().decode([ContentBlock].self, from: data), blocks)
    }

    func testSavingAHandoutNeverOverwritesWhatIsAlreadyInTheOutbox() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = HandoutStore(folder: folder.appendingPathComponent(HandoutStore.room, isDirectory: true))
        let name = "einlesen-aus-fotos-A-20261117-K7QX.md"

        XCTAssertEqual(store.save(Self.handout), .saved(name))
        let first = folder.appendingPathComponent(HandoutStore.room).appendingPathComponent(name)
        XCTAssertEqual(try String(contentsOf: first, encoding: .utf8), Self.handout.text)

        XCTAssertEqual(store.save(Self.handout), .kept(name))

        let edited = "Vom Nutzer angepasst"
        try Data(edited.utf8).write(to: first)
        XCTAssertEqual(store.save(Self.handout), .saved("einlesen-aus-fotos-A-20261117-K7QX-2.md"))
        XCTAssertEqual(try String(contentsOf: first, encoding: .utf8), edited)

        let odd = Handout(pack: "../a/b", version: "1", vehicle: nil, order: "A-1", target: "t", title: "x", text: "y")
        XCTAssertEqual(store.save(odd), .saved("a-b-A-1.md"))
    }
}
