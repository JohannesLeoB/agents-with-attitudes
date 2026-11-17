import Core
import Shell
import SwiftUI
import Observation

public enum DetailTab: String, CaseIterable, Identifiable {
    case master, stock, media, parts, history
    public var id: String { rawValue }

    public var key: String { "stash.tab." + rawValue }
}
