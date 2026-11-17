import Foundation

public enum EditorKind: String, CaseIterable, Identifiable, Sendable {
    case draw
    case configurator
    case plan
    case board
    case render

    public var id: String { rawValue }

    public var key: String { "draws.editor." + rawValue }

    public var subtitleKey: String { "draws.editor.sub." + rawValue }

    public var layers: [EditorLayer] { EditorLayer.layers(of: self) }

    public var live: Bool { self == .configurator || self == .plan }
}

public enum PlanMode: String, CaseIterable, Identifiable, Sendable {
    case sheet
    case compare

    public var id: String { rawValue }

    public var key: String { "draws.plan.mode." + rawValue }
}
