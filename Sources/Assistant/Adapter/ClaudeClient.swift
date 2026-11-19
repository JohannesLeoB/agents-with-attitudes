import Core
import Foundation
import Hub

public struct ClaudeClient: ConversationPort {
    public static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    static let apiVersion = "2023-06-01"
    static let plainTimeout: TimeInterval = 30
    static let attachmentTimeout: TimeInterval = 90
    static let webTimeout: TimeInterval = 180

    private let keys: any KeyPort
    private let http: any HttpPort
    private let attachments: AttachmentStore?
    private let baseURL: URL
    private let usage: (any UsagePort)?
    private let models: any ModelPort
    private let wait: @Sendable (Int) async throws -> Void

    public init(keys: any KeyPort, http: any HttpPort, attachments: AttachmentStore? = nil,
                baseURL: URL = ClaudeClient.endpoint, usage: (any UsagePort)? = nil, models: (any ModelPort)? = nil,
                wait: @escaping @Sendable (Int) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }) {
        self.usage = usage
        self.keys = keys
        self.http = http
        self.attachments = attachments
        self.baseURL = baseURL
        self.models = models ?? ServerModels(http: http)
        self.wait = wait
    }

    public func respond(_ request: ConversationRequest) async throws -> Reply {
        let (key, target) = try await prepare()
        let urlRequest = try build(request, key: key, target: target, stream: false)
        var retried = false
        while true {
            let (data, response) = try await http.data(for: urlRequest)
            guard let status = response as? HTTPURLResponse else { throw ClaudeFailure.invalidResponse }
            if (200...299).contains(status.statusCode) {
                let reply = try Self.parse(data)
                if let used = reply.usage { usage?.book(used, model: target.id, at: Date()) }
                return reply
            }
            guard retried == false, let delay = Self.retryDelay(status) else {
                throw Self.failure(status: status.statusCode, response: status)
            }
            retried = true
            try await wait(delay)
        }
    }

    public func compacts() async -> Bool {
        guard let (_, target) = try? await prepare() else { return false }
        return target.current
    }

    public func stream(_ request: ConversationRequest) -> AsyncThrowingStream<StreamPart, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (key, target) = try await prepare()
                    let urlRequest = try build(request, key: key, target: target, stream: true)
                    let lines = try await openStream(urlRequest)
                    var counted: TokenUsage?
                    var assembly = StreamAssembly()
                    for try await line in lines {
                        for part in try Self.parts(of: line, assembly: &assembly) { continuation.yield(part) }
                        counted = Self.streamUsage(from: line, merging: counted)
                    }
                    if let counted {
                        usage?.book(counted, model: target.id, at: Date())
                        continuation.yield(.usage(counted, model: target.id))
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    static func parts(of line: String, assembly: inout StreamAssembly) throws -> [StreamPart] {
        var parts: [StreamPart] = []
        if let delta = try delta(from: line) { parts.append(.text(delta)) }
        if let event = event(from: line) {
            if let block = assembly.take(event) { parts.append(.block(block)) }
            if let container = container(in: event) { parts.append(.container(container)) }
        }
        if let reason = stopReason(from: line) { parts.append(.stop(reason)) }
        return parts
    }

    private func prepare() async throws -> (ClaudeKey, ModelTarget) {
        guard let key = await keys.claudeKey() else { throw ClaudeFailure.notConnected }
        let list = try await models.models(apiKey: key.apiKey, fresh: false)
        guard let target = ModelRule.target(chosen: key.model, in: list) else { throw ClaudeFailure.noModel }
        return (key, target)
    }

    private func openStream(_ urlRequest: URLRequest) async throws -> AsyncThrowingStream<String, any Error> {
        var retried = false
        while true {
            let (lines, response) = try await http.lines(for: urlRequest)
            guard let status = response as? HTTPURLResponse else { throw ClaudeFailure.invalidResponse }
            if (200...299).contains(status.statusCode) { return lines }
            guard retried == false, let delay = Self.retryDelay(status) else {
                throw Self.failure(status: status.statusCode, response: status)
            }
            retried = true
            try await wait(delay)
        }
    }

    static func retryDelay(_ response: HTTPURLResponse) -> Int? {
        guard response.statusCode == 429 || response.statusCode == 529 else { return nil }
        return response.value(forHTTPHeaderField: "retry-after").flatMap { Int($0.trimmingCharacters(in: .whitespaces)) }
    }

    func build(_ request: ConversationRequest, key: ClaudeKey, target: ModelTarget, stream: Bool) throws -> URLRequest {
        let tools = Self.arrange(request.tools, searches: target.current)
        let system = Self.systemBlocks(from: request.system)
        let payload = WirePayload(
            model: target.id, maxTokens: target.maxTokens,
            system: system.isEmpty ? nil : system,
            messages: Self.sanitize(wire(request.messages, sharesFiles: request.sharesFiles, compacts: target.current)),
            tools: tools.isEmpty ? nil : tools,
            stream: stream ? true : nil,
            container: request.container,
            contextManagement: target.current ? .compaction : nil)
        var urlRequest = URLRequest(url: baseURL)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(key.apiKey, forHTTPHeaderField: "x-api-key")
        urlRequest.setValue(Self.apiVersion, forHTTPHeaderField: "anthropic-version")
        if target.current { urlRequest.setValue(ContextManagement.compactionBeta, forHTTPHeaderField: "anthropic-beta") }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        urlRequest.httpBody = try encoder.encode(payload)
        let carrier = Self.attachmentCarrier(in: request.messages, sharesFiles: request.sharesFiles)
        let searches = request.tools.contains { $0.type != nil }
        urlRequest.timeoutInterval = searches ? Self.webTimeout : carrier == nil ? Self.plainTimeout : Self.attachmentTimeout
        return urlRequest
    }

    static func arrange(_ tools: [ToolDefinition], searches: Bool) -> [ToolDefinition] {
        var arranged = tools
        if searches, tools.contains(where: { $0.deferLoading == true }) {
            arranged.insert(ToolDefinition.toolSearch, at: 0)
        } else {
            for index in arranged.indices { arranged[index].deferLoading = nil }
        }
        if let last = arranged.lastIndex(where: { $0.deferLoading != true }) { arranged[last].cacheControl = CacheControl() }
        return arranged
    }

    static func hasAttachment(_ message: Message) -> Bool {
        message.blocks.contains {
            switch $0 {
            case .image, .document: true
            default: false
            }
        }
    }

    static func carriesToolResults(_ message: Message) -> Bool {
        message.blocks.contains { if case .toolResult = $0 { true } else { false } }
    }

    static func attachmentCarrier(in messages: [Message], sharesFiles: Bool) -> UUID? {
        guard sharesFiles, let question = messages.last(where: { $0.role == .user && carriesToolResults($0) == false }),
              hasAttachment(question) else { return nil }
        return question.id
    }

    func wire(_ messages: [Message], sharesFiles: Bool, compacts: Bool = true) -> [WireMessage] {
        let carrier = Self.attachmentCarrier(in: messages, sharesFiles: sharesFiles)
        return messages.map { message in
            var kept = message
            if compacts == false { kept.blocks.removeAll(where: ContentEngine.isCompaction) }
            return wire(kept, withAttachmentData: message.id == carrier)
        }
    }

    func attachmentBlock(_ ref: AttachmentRef, withData: Bool) -> WireBlock {
        let placeholder = WireBlock.text("[attachment: \(ref.fileName)]")
        guard withData, let data = attachments?.data(for: ref),
              let kind = AttachmentKind(mimeType: ref.mimeType) else { return placeholder }
        switch kind {
        case .image:
            return .image(mediaType: ref.mimeType, base64: data.base64EncodedString())
        case .pdf:
            return .document(mediaType: ref.mimeType, base64: data.base64EncodedString(), title: ref.fileName)
        case .text:
            guard let text = String(data: data, encoding: .utf8) else { return placeholder }
            return .textDocument(text: String(text.prefix(AttachmentStore.textCharacterLimit)), title: ref.fileName)
        case .link:
            return .text("[link: \(String(decoding: data, as: UTF8.self))]")
        }
    }

    func wire(_ message: Message, withAttachmentData: Bool) -> WireMessage {
        var blocks: [WireBlock] = []
        for block in message.blocks {
            switch block {
            case .text(let text):
                blocks.append(.text(ProseEngine.uncited(text)))
            case .toolUse(let id, let name, let inputJSON):
                let input = (try? JSONDecoder().decode(JSONValue.self, from: inputJSON)) ?? .object([:])
                blocks.append(.toolUse(id: id, name: ToolRegistry.currentName(name), input: input))
            case .toolResult(let toolUseID, let summary, let isError):
                blocks.append(.toolResult(toolUseID: toolUseID, content: summary, isError: isError))
            case .image(let ref), .document(let ref):
                blocks.insert(attachmentBlock(ref, withData: withAttachmentData), at: 0)
            case .verbatim(let data):
                if let value = try? JSONDecoder().decode(JSONValue.self, from: data) { blocks.append(.raw(value)) }
            case .toolActivity, .toolStep, .calendarLink, .contactDraft, .mailDraft, .driveFiles, .estimate, .estimateBreakdown,
                 .airtableContactDraft, .taskChangeDraft, .appointmentDraft, .cartDraft, .fileDraft, .stockChange, .proposal,
                 .toolRunning, .handout, .unreadable, .sources, .answerFile:
                break
            }
        }
        if blocks.isEmpty { blocks = [.text(" ")] }
        return WireMessage(role: message.role.rawValue, content: blocks)
    }

    static func sanitize(_ messages: [WireMessage]) -> [WireMessage] {
        var cleaned: [WireMessage] = []
        for message in messages {
            let content = message.content.filter { isBlank($0) == false }
            guard content.isEmpty == false else { continue }
            cleaned.append(WireMessage(role: message.role, content: content))
        }
        while let first = cleaned.first, first.role != "user", first.content.allSatisfy(isText) {
            cleaned.removeFirst()
        }
        var merged: [WireMessage] = []
        for message in cleaned {
            if var last = merged.last, last.role == message.role {
                last.content += message.content
                merged[merged.count - 1] = last
            } else {
                merged.append(message)
            }
        }
        if merged.isEmpty { return [WireMessage(role: "user", content: [.text("\u{2026}")])] }
        return merged
    }

    private static func isBlank(_ block: WireBlock) -> Bool {
        if case .text(let text) = block { return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return false
    }

    private static func isText(_ block: WireBlock) -> Bool {
        if case .text = block { return true }
        return false
    }

    static func systemBlocks(from system: String) -> [SystemBlock] {
        let parts = system.components(separatedBy: Grounding.volatileMarker)
        guard parts.count == 2, parts[1].isEmpty == false else {
            return blank(system) ? [] : [SystemBlock(text: system, cacheControl: CacheControl())]
        }
        guard blank(parts[0]) == false else { return [SystemBlock(text: parts[1], cacheControl: nil)] }
        return [SystemBlock(text: parts[0], cacheControl: CacheControl()), SystemBlock(text: parts[1], cacheControl: nil)]
    }

    private static func blank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    static func usage(_ object: [String: Any]) -> TokenUsage? {
        guard let usage = object["usage"] as? [String: Any] else { return nil }
        func number(_ key: String) -> Int { usage[key] as? Int ?? 0 }
        let iterations = usage["iterations"] as? [[String: Any]] ?? []
        func total(_ key: String) -> Int {
            iterations.isEmpty ? number(key) : iterations.reduce(0) { $0 + ($1[key] as? Int ?? 0) }
        }
        return TokenUsage(input: total("input_tokens"), output: total("output_tokens"),
                          cacheRead: number("cache_read_input_tokens"), cacheWrite: number("cache_creation_input_tokens"))
    }

    static func streamUsage(from line: String, merging current: TokenUsage?) -> TokenUsage? {
        guard line.hasPrefix("data: "), let data = String(line.dropFirst(6)).data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return current }
        switch object["type"] as? String {
        case "message_start":
            let message = object["message"] as? [String: Any] ?? [:]
            return usage(message) ?? current
        case "message_delta":
            guard let fields = object["usage"] as? [String: Any], fields["output_tokens"] is Int,
                  let counted = usage(object) else { return current }
            let base = current ?? TokenUsage(input: 0, output: 0, cacheRead: 0, cacheWrite: 0)
            return TokenUsage(input: max(base.input, counted.input), output: counted.output,
                              cacheRead: max(base.cacheRead, counted.cacheRead), cacheWrite: max(base.cacheWrite, counted.cacheWrite))
        default:
            return current
        }
    }

    static func parse(_ data: Data) throws -> Reply {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ClaudeFailure.decodingFailed
        }
        var texts: [String] = []
        var paragraph = ""
        var toolUses: [ToolUse] = []
        var content: [ContentBlock] = []
        for block in object["content"] as? [[String: Any]] ?? [] {
            if let piece = ContentEngine.block(block) { content.append(piece) }
            if block["type"] as? String == "text" {
                paragraph += block["text"] as? String ?? ""
                continue
            }
            texts.append(paragraph)
            paragraph = ""
            if block["type"] as? String == "tool_use" {
                let input = block["input"] as? [String: Any] ?? [:]
                let inputData = (try? JSONSerialization.data(withJSONObject: input)) ?? Data("{}".utf8)
                toolUses.append(ToolUse(id: block["id"] as? String ?? "", name: block["name"] as? String ?? "", inputJSON: inputData))
            }
        }
        texts = (texts + [paragraph]).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { $0.isEmpty == false }
        return Reply(text: texts.joined(separator: "\n\n"), toolUses: toolUses,
                     stopReason: object["stop_reason"] as? String, usage: usage(object), model: object["model"] as? String,
                     content: content, container: containerID(object["container"]))
    }

    static func event(from line: String) -> [String: Any]? {
        guard line.hasPrefix("data: "), let data = String(line.dropFirst(6)).data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    static func container(in event: [String: Any]) -> String? {
        switch event["type"] as? String {
        case "message_start": containerID((event["message"] as? [String: Any])?["container"])
        case "message_delta": containerID((event["delta"] as? [String: Any])?["container"])
        default: nil
        }
    }

    private static func containerID(_ value: Any?) -> String? {
        guard let id = (value as? [String: Any])?["id"] as? String, id.isEmpty == false else { return nil }
        return id
    }

    static func stopReason(from line: String) -> String? {
        guard line.hasPrefix("data: "), let data = String(line.dropFirst(6)).data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              object["type"] as? String == "message_delta" else { return nil }
        return (object["delta"] as? [String: Any])?["stop_reason"] as? String
    }

    static func delta(from line: String) throws -> String? {
        guard line.hasPrefix("data: ") else { return nil }
        let json = String(line.dropFirst(6))
        guard json != "[DONE]", let data = json.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if object["type"] as? String == "error" { throw ClaudeFailure.streamInterrupted }
        guard object["type"] as? String == "content_block_delta",
              let delta = object["delta"] as? [String: Any],
              delta["type"] as? String == "text_delta" else { return nil }
        return delta["text"] as? String
    }

    static func failure(status: Int, response: HTTPURLResponse) -> ClaudeFailure {
        switch status {
        case 429: .rateLimited(retryAfter: response.value(forHTTPHeaderField: "retry-after").flatMap { Int($0) })
        case 529: .overloaded
        default: .httpError(status)
        }
    }
}

public struct ClaudeCheck: ConnectionCheckPort {
    private let models: any ModelPort

    public init(models: any ModelPort) {
        self.models = models
    }

    public var catalogID: String { "claude" }

    public func check(_ values: KeyValues) async throws -> String? {
        let list: [ClaudeModel]
        do {
            list = try await models.models(apiKey: values["key"], fresh: true)
        } catch ClaudeFailure.decodingFailed, ClaudeFailure.invalidResponse {
            throw ShapeFailure()
        }
        guard list.isEmpty == false else { throw ShapeFailure() }
        return nil
    }

    private struct ShapeFailure: ShapeErrorPort {}
}

extension URLSession: HttpPort {
    public func lines(for request: URLRequest) async throws -> (AsyncThrowingStream<String, any Error>, URLResponse) {
        let (bytes, response) = try await self.bytes(for: request)
        let stream = AsyncThrowingStream<String, any Error> { continuation in
            let task = Task {
                do {
                    for try await line in bytes.lines { continuation.yield(line) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
        return (stream, response)
    }
}
