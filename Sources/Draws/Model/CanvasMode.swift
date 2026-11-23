import Foundation

public enum CanvasMode: String, CaseIterable, Identifiable, Sendable {
    case select
    case pen
    case eraser
    case line
    case measure
    case calibrate
    case symbol
    case text

    public var id: String { rawValue }

    public static let working: [CanvasMode] = [.select, .pen, .eraser, .line, .measure, .symbol, .text, .calibrate]

    public var key: String { "draws.tool." + rawValue }
}
