import Foundation

public enum CanvasMode: String, CaseIterable, Identifiable, Sendable {
    case select
    case line
    case measure
    case symbol
    case text

    public var id: String { rawValue }

    public static let working: [CanvasMode] = [.select, .line, .measure]

    public var key: String { "draws.tool." + rawValue }
}
