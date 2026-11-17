import Foundation
import Hub

public struct ProjectRootAccess: Sendable {
    public let url: URL
    let stop: @Sendable () -> Void
}

public struct FolderConnectorStore: Sendable {
    static let schemeKey = "projects.folder.scheme"
    static let rootKey = "projects.folder.root"

    private let settings: any SettingPort

    public init(settings: any SettingPort) {
        self.settings = settings
    }

    public func scheme() -> FolderScheme {
        (try? settings.value(Self.schemeKey, as: FolderScheme.self)) ?? .empty
    }

    public func save(_ scheme: FolderScheme) throws {
        try settings.store(scheme, forKey: Self.schemeKey)
    }

    public func bookmark() -> Data? {
        try? settings.value(Self.rootKey, as: Data.self)
    }

    public func choose(_ url: URL) throws -> Data {
        let bookmark = try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
        try settings.store(bookmark, forKey: Self.rootKey)
        return bookmark
    }

    public func forget() throws {
        try settings.remove(key: Self.rootKey)
    }

    public func open(_ bookmark: Data) -> ProjectRootAccess? {
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &stale)
        else { return nil }
        let scoped = url.startAccessingSecurityScopedResource()
        if stale, let renewed = try? url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil) {
            try? settings.store(renewed, forKey: Self.rootKey)
        }
        return ProjectRootAccess(url: url) { if scoped { url.stopAccessingSecurityScopedResource() } }
    }
}
