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

    static func layers(of editor: EditorKind) -> [EditorLayer] {
        switch editor {
        case .survey: [EditorLayer(editor, "total", .ink), EditorLayer(editor, "water", .coral), EditorLayer(editor, "details", .apricot)]
        case .sketch:
            [EditorLayer(editor, "existing", .inkTertiary), EditorLayer(editor, "new", .ink), EditorLayer(editor, "remove", .coral),
             EditorLayer(editor, "note", .apricot)]
        case .configurator: [EditorLayer(editor, "base", .ink), EditorLayer(editor, "top", .inkSecondary), EditorLayer(editor, "plinth", .inkTertiary)]
        case .board: [EditorLayer(editor, "material", .apricot), EditorLayer(editor, "references", .rose)]
        case .plan: [EditorLayer(editor, "view", .ink), EditorLayer(editor, "dimensions", .inkSecondary), EditorLayer(editor, "titleBlock", .inkTertiary)]
        case .compare: [EditorLayer(editor, "base", .inkTertiary), EditorLayer(editor, "against", .ink), EditorLayer(editor, "differences", .coral)]
        case .render: [EditorLayer(editor, "geometry", .ink), EditorLayer(editor, "slots", .apricot)]
        }
    }
}
