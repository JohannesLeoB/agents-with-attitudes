import Foundation

public enum FolderBookmarkStore {
    public static func bookmark(for url: URL) throws -> Data {
        try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    public static func open(_ bookmark: Data) -> RememberedFolder? {
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
        return RememberedFolder(url: url, renewed: stale ? try? Self.bookmark(for: url) : nil)
    }
}
