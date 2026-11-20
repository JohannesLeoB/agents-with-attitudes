import Core
import Shell
import SwiftUI
import Observation

public enum Workspace: Hashable {
    case items(SidebarFilter)
    case basket(UUID)
    case checkouts
    case reorder
    case project(UUID)
}
