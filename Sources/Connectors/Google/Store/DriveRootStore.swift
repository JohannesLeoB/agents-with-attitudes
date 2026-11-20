import Core
import Foundation
import Hub

public struct DriveRootStore: Sendable {
    static let key = "google.drive.projectsRoot"

    private let settings: SettingStore
    private let configured: String

    public init(settings: SettingStore, configured: String = "") {
        self.settings = settings
        self.configured = configured
    }

    public func current() -> DriveRoot? {
        do {
            if let root = try settings.value(Self.key, as: DriveRoot.self), !root.id.isEmpty { return root }
        } catch {
            Log.failure("DriveRootUnreadable", detail: String(describing: error))
        }
        return configured.isEmpty ? nil : DriveRoot(id: configured, name: "")
    }

    public func choose(_ root: DriveRoot) throws {
        try settings.store(root, forKey: Self.key)
    }
}
