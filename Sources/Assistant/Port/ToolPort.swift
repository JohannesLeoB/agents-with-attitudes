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
    var sharesPrompt: Bool { get }
    var readsForeignText: Bool { get }
    func promptKeys(available: Set<String>) -> [String]
    func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult
}

public extension ToolPort {
    var manifestID: String { ToolManifest.umbrellaID }
    var activityKey: String { "assistant.activity." + name }
    var runningKey: String { "assistant.running." + access.rawValue }
    var sharesPrompt: Bool { false }
    var readsForeignText: Bool { false }

    func promptKeys(available: Set<String>) -> [String] { [promptKey] }
    var descriptionKey: String { "assistant.tool." + name + ".description" }
    var promptKey: String { "assistant.tool." + name + ".prompt" }

    func parameterKey(_ parameter: String) -> String {
        "assistant.tool." + name + ".param." + parameter
    }
}
