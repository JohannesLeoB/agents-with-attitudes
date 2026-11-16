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

extension EnvironmentValues {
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
