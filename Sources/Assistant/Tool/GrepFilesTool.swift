import Foundation

public struct GrepFilesTool: ToolPort {
    private let files: EarthFileStore

    public init(files: EarthFileStore) {
        self.files = files
    }

    public static let toolName = "grep_files"

    public var name: String { Self.toolName }
    public var readsForeignText: Bool { true }
    public var sharesPrompt: Bool { true }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] { [ToolParameter("pattern", required: true), ToolParameter("path"), ToolParameter("glob")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let pattern = input.values["pattern"] ?? ""
        do {
            let hits = try files.grep(pattern, in: input.text("path"), glob: input.optionalText("glob"))
            guard hits.isEmpty == false else { return ToolResult(.make("assistant.earth.noHits", pattern)) }
            let lines = hits.map { "\($0.path):\($0.line): \($0.text)" }
            return ToolResult(lines: [.make("assistant.earth.hits", pattern, String(hits.count)), .raw(lines.joined(separator: "\n"))])
        } catch {
            return EarthFileText.failure(error)
        }
    }
}
