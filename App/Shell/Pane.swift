import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

@MainActor
protocol Pane {
    var stackEmpty: Bool { get }
    var badge: Int { get }
    var opened: Int { get }
    var limits: AreaLimits { get }
    var toast: AnyView? { get }
    var brief: AreaBrief? { get }
    var mention: Mention? { get }
    func ownsHead(_ lane: LaneKind) -> Bool
    func title(_ lane: LaneKind) -> PaneTitle?
    func name(_ lane: LaneKind) -> PaneTitle?
    func hidesTitle(_ lane: LaneKind) -> Bool
    func marks(_ lane: LaneKind, height: Double) -> AnyView?
    func content(_ lane: LaneKind) -> AnyView
    func floating() -> AnyView?
    func undo() -> Bool
}

extension Pane {
    var stackEmpty: Bool { false }

    var badge: Int { 0 }

    var opened: Int { 0 }

    var limits: AreaLimits { AreaLimits() }

    var toast: AnyView? { nil }

    var brief: AreaBrief? { nil }

    var mention: Mention? { nil }

    func ownsHead(_ lane: LaneKind) -> Bool { false }

    func title(_ lane: LaneKind) -> PaneTitle? { nil }

    func name(_ lane: LaneKind) -> PaneTitle? { title(lane) }

    func hidesTitle(_ lane: LaneKind) -> Bool { false }

    func marks(_ lane: LaneKind, height: Double) -> AnyView? { nil }

    func floating() -> AnyView? { nil }

    func undo() -> Bool { false }
}
