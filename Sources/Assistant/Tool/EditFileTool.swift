import Foundation

public struct EditFileTool: ToolPort {
    private let files: EarthFileStore

    public init(files: EarthFileStore) {
        self.files = files
    }

    public static let toolName = "edit_file"
    public var name: String { Self.toolName }
    public var sharesPrompt: Bool { true }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] {
        [ToolParameter("path", required: true), ToolParameter("old_text", required: true), ToolParameter("new_text", required: true),
         ToolParameter("replace_all", kind: .boolean)]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let path = input.text("path")
        do {
            let count = try files.edit(path, old: input.values["old_text"] ?? "", new: input.values["new_text"] ?? "",
                                       all: input.flag("replace_all"))
            return ToolResult(.make("assistant.earth.edited", path, String(count)))
        } catch {
            return EarthFileText.failure(error)
        }
    }
}
