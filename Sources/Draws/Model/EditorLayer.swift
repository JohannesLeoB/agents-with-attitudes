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
    public static let sketchInstallation = EditorLayer(.draw, "water", .coral)
    public static let sketchNew = EditorLayer(.draw, "new", .ink)
    public static let sketchNotes = EditorLayer(.draw, "note", .apricot)

    public static func sketchLayer(named name: String) -> EditorLayer {
        layers(of: .draw).first { $0.id == EditorKind.draw.rawValue + "." + name } ?? sketchNotes
    }

    public static func sketchLayer(for kind: SketchKind) -> EditorLayer {
        switch kind {
        case .line: sketchWalls
        case .measure: sketchTotals
        }
    }

    static func layers(of editor: EditorKind) -> [EditorLayer] {
        switch editor {
        case .draw:
            [sketchTotals, sketchInstallation, sketchWalls, sketchNew, sketchNotes]
        case .configurator: [base, top, plinth]
        case .plan: [view, dimensions, legend, titleBlock, differences]
        case .board: [EditorLayer(editor, "material", .apricot), EditorLayer(editor, "references", .rose)]
        case .render: [EditorLayer(editor, "geometry", .ink), EditorLayer(editor, "slots", .apricot)]
        case .files: []
        }
    }
}
