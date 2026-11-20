import Core
import Foundation
import Hub

public struct FolderConnectorStore: Sendable {
    static let schemeKey = "projects.folder.scheme"
    static let rootKey = "projects.folder.root"

    private let settings: any SettingPort

    public init(settings: any SettingPort) {
        self.settings = settings
    }

    public func scheme() throws -> FolderScheme {
        try settings.value(Self.schemeKey, as: FolderScheme.self) ?? .empty
    }

    public func save(_ scheme: FolderScheme) throws {
        try settings.store(scheme, forKey: Self.schemeKey)
    }

    public func bookmark() -> Data? {
        try? settings.value(Self.rootKey, as: Data.self)
    }

    public func choose(_ url: URL) throws -> Data {
        let bookmark = try FolderBookmarkStore.bookmark(for: url)
        try settings.store(bookmark, forKey: Self.rootKey)
        return bookmark
    }

    public func forget() throws {
        try settings.remove(key: Self.rootKey)
    }

    public func open(_ bookmark: Data) -> URL? {
        guard let folder = FolderBookmarkStore.open(bookmark) else { return nil }
        if let renewed = folder.renewed { try? settings.store(renewed, forKey: Self.rootKey) }
        return folder.url
    }
}
