import Design
import Shell
import SwiftUI

private struct AppLockedKey: EnvironmentKey {
    static let defaultValue = false
}

private struct DeskKey: EnvironmentKey {
    static let defaultValue: DeskState? = nil
}

private struct LaneVisibleWidthKey: EnvironmentKey {
    static let defaultValue = CGFloat.infinity
}

private struct HeadToolKey: EnvironmentKey {
    static let defaultValue = false
}

private struct RowSelectedKey: EnvironmentKey {
    static let defaultValue = false
}

private struct AppearanceKey: EnvironmentKey {
    static let defaultValue = Appearance(dark: false, still: false)
}

private struct NarrowCardKey: EnvironmentKey {
    static let defaultValue = false
}

private struct PillRoomKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    public var appearance: Appearance {
        get { self[AppearanceKey.self] }
        set { self[AppearanceKey.self] = newValue }
    }

    public var narrowCard: Bool {
        get { self[NarrowCardKey.self] }
        set { self[NarrowCardKey.self] = newValue }
    }

    public var pillRoom: CGFloat? {
        get { self[PillRoomKey.self] }
        set { self[PillRoomKey.self] = newValue }
    }

    public var headTool: Bool {
        get { self[HeadToolKey.self] }
        set { self[HeadToolKey.self] = newValue }
    }

    public var rowSelected: Bool {
        get { self[RowSelectedKey.self] }
        set { self[RowSelectedKey.self] = newValue }
    }

    public var appLocked: Bool {
        get { self[AppLockedKey.self] }
        set { self[AppLockedKey.self] = newValue }
    }

    public var desk: DeskState? {
        get { self[DeskKey.self] }
        set { self[DeskKey.self] = newValue }
    }

    public var laneVisibleWidth: CGFloat {
        get { self[LaneVisibleWidthKey.self] }
        set { self[LaneVisibleWidthKey.self] = newValue }
    }
}
