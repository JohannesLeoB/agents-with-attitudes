import Foundation
import Hub
import Observation

public struct ClaudeModel: Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let maxTokens: Int?
    public let active: Bool
    public let current: Bool

    public init(id: String, name: String, maxTokens: Int?, active: Bool = true, current: Bool = false) {
        self.id = id
        self.name = name
        self.maxTokens = maxTokens
        self.active = active
        self.current = current
    }
}

struct ModelTarget: Equatable, Sendable {
    let id: String
    let maxTokens: Int
    var current = false
}

public protocol ModelPort: Sendable {
    func models(apiKey: String, fresh: Bool) async throws -> [ClaudeModel]
}

public struct ModelListFailure: StatusErrorPort, Equatable {
    public let status: Int
    public let reason: String?
}

public actor ServerModels: ModelPort {
    public static let endpoint = URL(string: "https://api.anthropic.com/v1/models?limit=1000")!

    private let http: any HttpPort
    private let url: URL
    private var held: [String: [ClaudeModel]] = [:]

    public init(http: any HttpPort, url: URL = ServerModels.endpoint) {
        self.http = http
        self.url = url
    }

    public func models(apiKey: String, fresh: Bool) async throws -> [ClaudeModel] {
        if fresh == false, let list = held[apiKey] { return list }
        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(ClaudeClient.apiVersion, forHTTPHeaderField: "anthropic-version")
        let (data, response) = try await http.data(for: request)
        guard let answer = response as? HTTPURLResponse else { throw ClaudeFailure.invalidResponse }
        guard (200...299).contains(answer.statusCode) else {
            throw ModelListFailure(status: answer.statusCode, reason: ModelRule.reason(in: data))
        }
        let list = try ModelRule.parse(data)
        held[apiKey] = list
        return list
    }
}

enum ModelRule {
    static let activeLifecycle = "active"

    static func parse(_ data: Data) throws -> [ClaudeModel] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entries = object["data"] as? [[String: Any]] else { throw ClaudeFailure.decodingFailed }
        return entries.compactMap { entry in
            guard let id = entry["id"] as? String, id.isEmpty == false else { return nil }
            let name = (entry["display_name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? id
            let lifecycle = entry["lifecycle"] as? String
            return ClaudeModel(id: id, name: name, maxTokens: entry["max_tokens"] as? Int,
                               active: lifecycle == nil || lifecycle == activeLifecycle, current: compacts(entry))
        }
    }

    static func compacts(_ entry: [String: Any]) -> Bool {
        let capabilities = entry["capabilities"] as? [String: Any]
        let management = capabilities?["context_management"] as? [String: Any]
        let edit = management?["compact_20260112"] as? [String: Any]
        return edit?["supported"] as? Bool ?? false
    }

    static func standard(in list: [ClaudeModel]) -> ClaudeModel? {
        list.first(where: \.active) ?? list.first
    }

    static func target(chosen: String?, in list: [ClaudeModel]) -> ModelTarget? {
        guard let model = list.first(where: { $0.id == chosen }) ?? standard(in: list),
              let cap = model.maxTokens ?? list.compactMap(\.maxTokens).min() else { return nil }
        return ModelTarget(id: model.id, maxTokens: cap, current: model.current)
    }

    static func reason(in data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let error = object["error"] as? [String: Any],
              let message = (error["message"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              message.isEmpty == false else { return nil }
        return message
    }
}

@MainActor
@Observable
public final class ModelChoiceState {
    public private(set) var models: [ClaudeModel] = []
    public private(set) var failed = false
    @ObservationIgnored private let port: any ModelPort
    @ObservationIgnored private let keys: any KeyPort

    public init(port: any ModelPort, keys: any KeyPort) {
        self.port = port
        self.keys = keys
    }

    public var standard: ClaudeModel? { ModelRule.standard(in: models) }

    public func load() async {
        guard let key = await keys.claudeKey() else {
            models = []
            return
        }
        do {
            models = try await port.models(apiKey: key.apiKey, fresh: true)
            failed = false
        } catch {
            failed = true
        }
    }
}
