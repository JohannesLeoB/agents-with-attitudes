import Foundation

public enum LayerTone: Sendable, Hashable {
    case ink
    case inkSecondary
    case inkTertiary
    case coral
    case apricot
    case rose
}

public struct EditorLayer: Identifiable, Hashable, Sendable {
    public let id: String
    public let tone: LayerTone

    public var key: String { "draws.layer." + id }

    init(_ editor: EditorKind, _ name: String, _ tone: LayerTone) {
        id = editor.rawValue + "." + name
        self.tone = tone
    }

    public static let base = EditorLayer(.configurator, "base", .ink)
    public static let top = EditorLayer(.configurator, "top", .inkSecondary)
    public static let plinth = EditorLayer(.configurator, "plinth", .inkTertiary)
    public static let view = EditorLayer(.plan, "view", .ink)
    public static let dimensions = EditorLayer(.plan, "dimensions", .inkSecondary)
    public static let legend = EditorLayer(.plan, "legend", .inkTertiary)
    public static let titleBlock = EditorLayer(.plan, "titleBlock", .inkTertiary)
    public static let differences = EditorLayer(.plan, "differences", .coral)

    public static let sketchWalls = EditorLayer(.draw, "existing", .inkTertiary)
    public static let sketchTotals = EditorLayer(.draw, "total", .ink)

    public static func sketchLayer(for kind: SketchKind) -> EditorLayer {
        switch kind {
        case .line: sketchWalls
        case .measure: sketchTotals
        }
    }

    static func layers(of editor: EditorKind) -> [EditorLayer] {
        switch editor {
        case .draw:
            [sketchTotals, EditorLayer(editor, "water", .coral), sketchWalls,
             EditorLayer(editor, "new", .ink), EditorLayer(editor, "note", .apricot)]
        case .configurator: [base, top, plinth]
        case .plan: [view, dimensions, legend, titleBlock, differences]
        case .board: [EditorLayer(editor, "material", .apricot), EditorLayer(editor, "references", .rose)]
        case .render: [EditorLayer(editor, "geometry", .ink), EditorLayer(editor, "slots", .apricot)]
        }
    }
}
