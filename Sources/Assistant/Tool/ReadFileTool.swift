import Foundation

public struct ReadFileTool: ToolPort {
    private let files: EarthFileStore

    public init(files: EarthFileStore) {
        self.files = files
    }

    public static let toolName = "read_file"
    public var name: String { Self.toolName }
    public var readsForeignText: Bool { true }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] {
        [ToolParameter("path", required: true), ToolParameter("offset", kind: .integer), ToolParameter("limit", kind: .integer)]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        do {
            let lines = try files.read(input.text("path"), offset: input.integer("offset"), limit: input.integer("limit"))
            return ToolResult(lines: [.make("assistant.earth.read", input.text("path"), String(lines.first), String(lines.total)),
                                      .raw(lines.text)])
        } catch {
            return EarthFileText.failure(error)
        }
    }
}
