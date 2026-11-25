import Foundation

public enum EditorKind: String, CaseIterable, Identifiable, Sendable {
    case draw
    case configurator
    case plan
    case compare
    case board
    case render
    case files

    public var id: String { rawValue }

    public var key: String { "draws.editor." + rawValue }

    public var subtitleKey: String { "draws.editor.sub." + rawValue }
    /// What the left lane holds in this editor, as its head names it.
    public var laneKey: String { "draws.lane." + rawValue }

    public var layers: [EditorLayer] { EditorLayer.layers(of: self) }

    public var live: Bool { self == .configurator || self == .plan }
}
