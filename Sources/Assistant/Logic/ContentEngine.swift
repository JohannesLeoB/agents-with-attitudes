import Foundation

enum ContentEngine {
    static func block(_ object: [String: Any]) -> ContentBlock? {
        if object["type"] as? String == "tool_use" {
            let input = object["input"] as? [String: Any] ?? [:]
            let inputData = (try? JSONSerialization.data(withJSONObject: input)) ?? Data("{}".utf8)
            return .toolUse(id: object["id"] as? String ?? "", name: object["name"] as? String ?? "", inputJSON: inputData)
        }
        guard let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
        return .verbatim(data)
    }

    static func object(_ block: ContentBlock) -> [String: Any]? {
        guard case .verbatim(let data) = block else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    static func isCompaction(_ block: ContentBlock) -> Bool {
        guard let object = object(block), object["type"] as? String == "compaction" else { return false }
        return (object["content"] as? String)?.isEmpty == false
    }

    static func isText(_ block: ContentBlock) -> Bool {
        if case .text = block { return true }
        return object(block)?["type"] as? String == "text"
    }

    static func sources(in blocks: [ContentBlock]) -> [WebSource] {
        var found: [WebSource] = []
        for object in blocks.compactMap(object) {
            switch object["type"] as? String {
            case "text":
                for citation in object["citations"] as? [[String: Any]] ?? [] {
                    guard let url = citation["url"] as? String, url.isEmpty == false else { continue }
                    found.append(WebSource(url: url, title: citation["title"] as? String ?? ""))
                }
            case "web_fetch_tool_result":
                guard let result = object["content"] as? [String: Any], result["type"] as? String == "web_fetch_result",
                      let url = result["url"] as? String, url.isEmpty == false else { continue }
                let document = result["content"] as? [String: Any] ?? [:]
                found.append(WebSource(url: url, title: document["title"] as? String ?? ""))
            default:
                continue
            }
        }
        return merge([], found)
    }

    static func merge(_ sources: [WebSource], _ more: [WebSource]) -> [WebSource] {
        var merged = sources
        for source in more where merged.contains(where: { $0.url == source.url }) == false {
            merged.append(source)
        }
        return merged
    }
}

struct WebTrail {
    private var calls: [String: WebStep] = [:]
    private var started: [String: ContinuousClock.Instant] = [:]
    private let timed: Bool

    init(timed: Bool = false) {
        self.timed = timed
    }

    var running: WebStep.Kind? { calls.values.first?.kind }

    mutating func read(_ blocks: [ContentBlock]) -> [WebStep] {
        var steps: [WebStep] = []
        for object in blocks.compactMap(ContentEngine.object) {
            switch object["type"] as? String {
            case "server_tool_use":
                guard let id = object["id"] as? String else { continue }
                let input = object["input"] as? [String: Any] ?? [:]
                switch object["name"] as? String {
                case ToolDefinition.webSearchName:
                    calls[id] = WebStep(kind: .search, detail: input["query"] as? String ?? "", failed: false)
                case ToolDefinition.webFetchName:
                    calls[id] = WebStep(kind: .fetch, detail: input["url"] as? String ?? "", failed: false)
                default:
                    continue
                }
                if timed { started[id] = .now }
            case "web_search_tool_result", "web_fetch_tool_result":
                guard let id = object["tool_use_id"] as? String, let call = calls.removeValue(forKey: id) else { continue }
                let seconds = started.removeValue(forKey: id).map { $0.duration(to: .now) / .seconds(1) }
                steps.append(WebStep(kind: call.kind, detail: call.detail, failed: Self.failed(object["content"]), seconds: seconds))
            default:
                continue
            }
        }
        return steps
    }

    private static func failed(_ content: Any?) -> Bool {
        guard let result = content as? [String: Any] else { return false }
        return (result["type"] as? String)?.hasSuffix("_error") == true
    }
}

struct StreamAssembly {
    private var open: [Int: [String: Any]] = [:]
    private var inputs: [Int: String] = [:]

    mutating func take(_ event: [String: Any]) -> ContentBlock? {
        guard let index = event["index"] as? Int else { return nil }
        switch event["type"] as? String {
        case "content_block_start":
            open[index] = event["content_block"] as? [String: Any] ?? [:]
            inputs[index] = ""
        case "content_block_delta":
            guard var block = open[index], let delta = event["delta"] as? [String: Any] else { return nil }
            switch delta["type"] as? String {
            case "text_delta":
                block["text"] = (block["text"] as? String ?? "") + (delta["text"] as? String ?? "")
            case "input_json_delta":
                inputs[index, default: ""] += delta["partial_json"] as? String ?? ""
            case "citations_delta":
                if let citation = delta["citation"] { block["citations"] = (block["citations"] as? [Any] ?? []) + [citation] }
            case "thinking_delta":
                block["thinking"] = (block["thinking"] as? String ?? "") + (delta["thinking"] as? String ?? "")
            case "signature_delta":
                block["signature"] = delta["signature"]
            case "compaction_delta":
                block["content"] = delta["content"]
            default:
                break
            }
            open[index] = block
        case "content_block_stop":
            guard var block = open.removeValue(forKey: index) else { return nil }
            if let json = inputs.removeValue(forKey: index), json.isEmpty == false,
               let input = try? JSONSerialization.jsonObject(with: Data(json.utf8)) {
                block["input"] = input
            }
            return ContentEngine.block(block)
        default:
            break
        }
        return nil
    }
}
