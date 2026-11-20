import Core
import Shell
import SwiftUI
import Observation

public enum ViewMode: String, CaseIterable, Identifiable {
    case table = "tabelle"
    case tiles = "kacheln"
    case stacks = "stapel"
    public var id: String { rawValue }

    public var key: String {
        switch self {
        case .table: "stash.view.table"
        case .tiles: "stash.view.tiles"
        case .stacks: "stash.view.stacks"
        }
    }

    public var glyph: Icon {
        switch self {
        case .table: .list
        case .tiles: .grid
        case .stacks: .fan
        }
    }
}
