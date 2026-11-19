import Foundation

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
