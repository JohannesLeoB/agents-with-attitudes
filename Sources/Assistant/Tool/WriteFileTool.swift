import Foundation

public struct WriteFileTool: ToolPort {
    private let files: EarthFileStore

    public init(files: EarthFileStore) {
        self.files = files
    }

    public static let toolName = "write_file"
    public var name: String { Self.toolName }
    public var sharesPrompt: Bool { true }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] { [ToolParameter("path", required: true), ToolParameter("content", required: true)] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let path = input.text("path")
        do {
            let created = try files.write(path, text: input.values["content"] ?? "")
            return ToolResult(.make(created ? "assistant.earth.created" : "assistant.earth.written", path))
        } catch {
            return EarthFileText.failure(error)
        }
    }
}
