import Foundation

enum EarthFileText {
    static func failure(_ failure: EarthFileFailure) -> ToolResult {
        switch failure {
        case .outside(let path): .failure("assistant.earth.outside", path)
        case .missing(let path): .failure("assistant.earth.missing", path)
        case .folder(let path): .failure("assistant.earth.folder", path)
        case .unreadable(let path): .failure("assistant.earth.unreadable", path)
        case .unmatched(let path): .failure("assistant.earth.unmatched", path)
        case .ambiguous(let path, let count): .failure("assistant.earth.ambiguous", path, String(count))
        case .badPattern(let pattern): .failure("assistant.earth.badPattern", pattern)
        case .failed(let detail): .failure("assistant.earth.failed", detail)
        case .closed(let path): .failure("assistant.earth.closed", path)
        }
    }
}

public struct ReadFileTool: ToolPort {
    private let files: EarthFileStore

    public init(files: EarthFileStore) {
        self.files = files
    }

    public var name: String { "read_file" }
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
