import AppKit
import Chrome
import Design
import Shell
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

enum StashFold {
    @MainActor
    static func lane(_ desk: DeskState?, _ lane: LaneKind, _ name: String, grows: Bool = true) -> LaneFold? {
        desk.map { LaneFold(desk: $0, lane: lane, name: name, grows: grows) }
    }
}
