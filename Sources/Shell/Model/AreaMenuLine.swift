import Design
import Foundation

public enum AreaMenuLine: Sendable, Equatable, Identifiable {
    case separator(Int)
    case entry(AreaEntry, Int)

    public var id: String {
        switch self {
        case .separator(let line): "separator." + String(line)
        case .entry(let entry, _): entry.id
        }
    }

    public var entry: AreaEntry? {
        if case .entry(let entry, _) = self { entry } else { nil }
    }
}
