import Shell
import SwiftUI

private struct AppLockedKey: EnvironmentKey {
    static let defaultValue = false
}

private struct DeskKey: EnvironmentKey {
    static let defaultValue: DeskState? = nil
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
}
