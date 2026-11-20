import Foundation

public enum EarthFileText {
    public static func key(_ failure: EarthFileFailure) -> String {
        switch failure {
        case .outside: "assistant.earth.outside"
        case .missing: "assistant.earth.missing"
        case .folder: "assistant.earth.folder"
        case .unreadable: "assistant.earth.unreadable"
        case .unmatched: "assistant.earth.unmatched"
        case .ambiguous: "assistant.earth.ambiguous"
        case .badPattern: "assistant.earth.badPattern"
        case .failed: "assistant.earth.failed"
        case .closed: "assistant.earth.closed"
        }
    }

    public static func arguments(_ failure: EarthFileFailure) -> [String] {
        switch failure {
        case .outside(let path), .missing(let path), .folder(let path), .unreadable(let path), .unmatched(let path),
             .closed(let path): [path]
        case .ambiguous(let path, let count): [path, String(count)]
        case .badPattern(let pattern): [pattern]
        case .failed(let detail): [detail]
        }
    }

    static func failure(_ failure: EarthFileFailure) -> ToolResult {
        ToolResult(.key(key(failure), arguments(failure)), isError: true)
    }
}
