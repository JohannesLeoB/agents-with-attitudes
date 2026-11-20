import Foundation
import Hub
import Observation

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
            failed = false
            return
        }
        do {
            models = try await port.models(apiKey: key.apiKey, fresh: true)
            failed = false
        } catch {
            models = []
            failed = true
        }
    }
}
