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
