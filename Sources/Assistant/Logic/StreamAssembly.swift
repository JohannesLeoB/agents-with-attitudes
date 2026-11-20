import Foundation

struct StreamAssembly {
    var stopped = false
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
