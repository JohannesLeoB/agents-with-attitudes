import Foundation

public enum EditorKind: String, CaseIterable, Identifiable, Sendable {
    case survey
    case sketch
    case configurator
    case board
    case plan
    case compare
    case render

    public var id: String { rawValue }

    public var key: String { "draws.editor." + rawValue }

    public var subtitleKey: String { "draws.editor.sub." + rawValue }

    public var live: Bool { self == .configurator }

    public var layers: [EditorLayer] { EditorLayer.layers(of: self) }
}
