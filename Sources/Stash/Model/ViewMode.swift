import Core
import Shell
import SwiftUI
import Observation

public enum ViewMode: String, CaseIterable, Identifiable {
    case table = "tabelle"
    case tiles = "kacheln"
    case stacks = "stapel"
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .table: "Tabelle"
        case .tiles: "Kacheln"
        case .stacks: "Stapel"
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
