import Foundation

public struct ListFilesTool: ToolPort {
    private let files: EarthFileStore

    public init(files: EarthFileStore) {
        self.files = files
    }

    public static let toolName = "list_files"

    public var name: String { Self.toolName }
    public var sharesPrompt: Bool { true }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] { [ToolParameter("path"), ToolParameter("recursive", kind: .boolean)] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let path = input.text("path")
        do {
            let entries = try files.list(path, deep: input.flag("recursive"))
            let place = path.isEmpty ? "alfa_earth" : path
            guard entries.isEmpty == false else { return ToolResult(.make("assistant.earth.empty", place)) }
            return ToolResult(lines: [.make("assistant.earth.listed", place, String(entries.count)), .raw(entries.joined(separator: "\n"))])
        } catch {
            return EarthFileText.failure(error)
        }
    }
}
