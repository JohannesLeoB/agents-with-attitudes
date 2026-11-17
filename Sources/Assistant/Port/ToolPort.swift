import Foundation

public protocol ToolPort: Sendable {
    var name: String { get }
    var access: ToolAccess { get }
    var privacy: PrivacyCategory { get }
    var kit: ToolKit { get }
    var parameters: [ToolParameter] { get }
    var manifestID: String { get }
    var activityKey: String { get }
    var runningKey: String { get }
    var documented: Bool { get }
    func promptKeys(available: Set<String>) -> [String]
    func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult
}

public extension ToolPort {
    var manifestID: String { ToolManifest.umbrellaID }
    var activityKey: String { "assistant.activity." + name }
    var runningKey: String { "assistant.running." + access.rawValue }
    var documented: Bool { true }

    func promptKeys(available: Set<String>) -> [String] { [promptKey] }
    var descriptionKey: String { "assistant.tool." + name + ".description" }
    var promptKey: String { "assistant.tool." + name + ".prompt" }

    func parameterKey(_ parameter: String) -> String {
        "assistant.tool." + name + ".param." + parameter
    }
}

public protocol TextPort: Sendable {
    func text(_ key: String, _ arguments: [String]) -> String
}

public protocol PrivacyPort: Sendable {
    func load() throws -> PrivacySettings
}

extension PrivacyPort {
    public func current() -> (settings: PrivacySettings, readable: Bool) {
        do {
            return (try load(), true)
        } catch {
            return (.closed, false)
        }
    }
}

public protocol AlarmPort: Sendable {
    func reschedule(_ todo: Todo) async
    func cancel(todoID: String) async
}
