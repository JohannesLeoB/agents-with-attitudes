import Foundation

public enum CanvasMode: String, CaseIterable, Identifiable, Sendable {
    case select
    case line
    case measure
    case calibrate
    case symbol
    case text

    public var id: String { rawValue }

    public static let working: [CanvasMode] = [.select, .line, .measure, .symbol, .text, .calibrate]

    public var key: String { "draws.tool." + rawValue }
}
