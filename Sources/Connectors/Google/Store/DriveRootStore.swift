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
        if let root = try? settings.value(Self.key, as: DriveRoot.self), !root.id.isEmpty { return root }
        return configured.isEmpty ? nil : DriveRoot(id: configured, name: "")
    }

    public func choose(_ root: DriveRoot) throws {
        try settings.store(root, forKey: Self.key)
    }
}
