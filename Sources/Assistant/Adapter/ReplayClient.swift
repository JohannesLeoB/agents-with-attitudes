import Foundation

public struct ReplayTurn: Decodable, Sendable {
    struct Source: Decodable, Sendable {
        let url: String
        let title: String
        let quote: String?
    }

    struct Piece: Decodable, Sendable {
        let text: String
        let chunks: [String]?
        let sources: [Source]?

        var parts: [String] {
            if let chunks, chunks.joined() == text { return chunks }
            return text.split(separator: " ", omittingEmptySubsequences: false).enumerated().map { index, word in
                index == 0 ? String(word) : " " + word
            }
        }
    }

    struct Call: Decodable, Sendable {
        let name: String
        let input: JSONValue
    }

    let wait: Double?
    let pace: Double?
    let answer: [Piece]?
    let tools: [Call]?
    let stop: String?

    var reason: String { stop ?? ((tools ?? []).isEmpty ? "end_turn" : "tool_use") }
}

public struct ReplayClient: ConversationPort {
    static let model = "replay"

    private let tape: ReplayTape

    public init(_ turns: [ReplayTurn]) {
        tape = ReplayTape(turns)
    }

    public var served: Int {
        get async { await tape.served }
    }

    public var left: Int {
        get async { await tape.left }
    }

    public func respond(_ request: ConversationRequest) async throws -> Reply {
        let (turn, number) = try await next()
        try await pause(turn.wait)
        return try ClaudeClient.parse(Self.encode(.object([
            "model": .string(Self.model), "stop_reason": .string(turn.reason), "content": .array(Self.content(turn, number: number)),
        ])))
    }

    public func stream(_ request: ConversationRequest) -> AsyncThrowingStream<StreamPart, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (turn, number) = try await next()
                    try await pause(turn.wait)
                    var assembly = StreamAssembly()
                    var counted: TokenUsage?
                    for (line, chunk) in try Self.lines(turn, number: number) {
                        if chunk { try await pause(turn.pace) }
                        for part in try ClaudeClient.parts(of: line, assembly: &assembly) { continuation.yield(part) }
                        counted = ClaudeClient.streamUsage(from: line, merging: counted)
                    }
                    if let counted { continuation.yield(.usage(counted, model: Self.model)) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func next() async throws -> (ReplayTurn, Int) {
        guard let next = await tape.take() else { throw ClaudeFailure.invalidResponse }
        return next
    }

    private func pause(_ seconds: Double?) async throws {
        guard let seconds, seconds > 0 else { return }
        try await Task.sleep(for: .seconds(seconds))
    }

    static func content(_ turn: ReplayTurn, number: Int) -> [JSONValue] {
        let texts: [JSONValue] = (turn.answer ?? []).map { piece in
            .object(["type": .string("text"), "text": .string(piece.text), "citations": .array((piece.sources ?? []).map(citation))])
        }
        let calls: [JSONValue] = (turn.tools ?? []).enumerated().map { index, call in
            .object(["type": .string("tool_use"), "id": .string(callID(number, index)), "name": .string(call.name), "input": call.input])
        }
        return texts + calls
    }

    static func lines(_ turn: ReplayTurn, number: Int) throws -> [(String, Bool)] {
        let opening = JSONValue.object(["input_tokens": .number(0), "output_tokens": .number(1)])
        var lines: [(String, Bool)] = [(try line(.object(["type": .string("message_start"),
                                                          "message": .object(["model": .string(model), "usage": opening])])), false)]
        var output = 0
        var index = 0
        for piece in turn.answer ?? [] {
            let start = JSONValue.object(["type": .string("text"), "text": .string("")])
            lines.append((try line(event("content_block_start", index, ["content_block": start])), false))
            for part in piece.parts {
                let delta = JSONValue.object(["type": .string("text_delta"), "text": .string(part)])
                lines.append((try line(event("content_block_delta", index, ["delta": delta])), true))
                output += 1
            }
            for source in piece.sources ?? [] {
                let delta = JSONValue.object(["type": .string("citations_delta"), "citation": citation(source)])
                lines.append((try line(event("content_block_delta", index, ["delta": delta])), false))
            }
            lines.append((try line(event("content_block_stop", index, [:])), false))
            index += 1
        }
        for (offset, call) in (turn.tools ?? []).enumerated() {
            let start = JSONValue.object(["type": .string("tool_use"), "id": .string(callID(number, offset)), "name": .string(call.name),
                                          "input": .object([:])])
            let json = String(decoding: try encode(call.input), as: UTF8.self)
            let delta = JSONValue.object(["type": .string("input_json_delta"), "partial_json": .string(json)])
            lines.append((try line(event("content_block_start", index, ["content_block": start])), false))
            lines.append((try line(event("content_block_delta", index, ["delta": delta])), true))
            lines.append((try line(event("content_block_stop", index, [:])), false))
            index += 1
            output += 1
        }
        let closing = JSONValue.object(["output_tokens": .number(Double(output))])
        lines.append((try line(.object(["type": .string("message_delta"), "delta": .object(["stop_reason": .string(turn.reason)]),
                                        "usage": closing])), false))
        lines.append((try line(.object(["type": .string("message_stop")])), false))
        return lines
    }

    static func citation(_ source: ReplayTurn.Source) -> JSONValue {
        .object(["type": .string("web_search_result_location"), "url": .string(source.url), "title": .string(source.title),
                 "cited_text": .string(source.quote ?? "")])
    }

    static func callID(_ number: Int, _ index: Int) -> String {
        "replay_" + String(number) + "_" + String(index)
    }

    static func event(_ type: String, _ index: Int, _ fields: [String: JSONValue]) -> JSONValue {
        .object(fields.merging(["type": .string(type), "index": .number(Double(index))]) { _, new in new })
    }

    static func line(_ value: JSONValue) throws -> String {
        "data: " + String(decoding: try encode(value), as: UTF8.self)
    }

    static func encode(_ value: JSONValue) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }
}

actor ReplayTape {
    private var turns: [ReplayTurn]
    private(set) var served = 0

    init(_ turns: [ReplayTurn]) {
        self.turns = turns
    }

    var left: Int { turns.count }

    func take() -> (ReplayTurn, Int)? {
        guard !turns.isEmpty else { return nil }
        served += 1
        return (turns.removeFirst(), served)
    }
}
