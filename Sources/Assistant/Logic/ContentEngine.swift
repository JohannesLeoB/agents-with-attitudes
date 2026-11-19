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
