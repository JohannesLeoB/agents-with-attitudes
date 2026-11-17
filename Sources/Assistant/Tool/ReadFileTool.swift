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

public struct WriteFileTool: ToolPort {
    private let files: EarthFileStore

    public init(files: EarthFileStore) {
        self.files = files
    }

    public var name: String { "write_file" }
    public var documented: Bool { false }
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

public struct EditFileTool: ToolPort {
    private let files: EarthFileStore

    public init(files: EarthFileStore) {
        self.files = files
    }

    public var name: String { "edit_file" }
    public var documented: Bool { false }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] {
        [ToolParameter("path", required: true), ToolParameter("old_text", required: true), ToolParameter("new_text", required: true),
         ToolParameter("replace_all")]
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

public struct ListFilesTool: ToolPort {
    private let files: EarthFileStore

    public init(files: EarthFileStore) {
        self.files = files
    }

    public var name: String { "list_files" }
    public var documented: Bool { false }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] { [ToolParameter("path"), ToolParameter("recursive")] }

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

public struct GrepFilesTool: ToolPort {
    private let files: EarthFileStore

    public init(files: EarthFileStore) {
        self.files = files
    }

    public var name: String { "grep_files" }
    public var documented: Bool { false }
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
