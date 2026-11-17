import Foundation

public enum MediaFolderReader {
    public static let firstBatch = 200
    public static let batch = 1000

    public static let keys: [URLResourceKey] = [
        .isDirectoryKey, .isPackageKey, .isHiddenKey, .fileSizeKey, .creationDateKey, .contentModificationDateKey, .contentTypeKey,
        .isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey, .fileIdentifierKey,
    ]

    public static func scan(_ root: MediaRoot, below path: String = "", sidecar: String) -> AsyncStream<[MediaFile]> {
        AsyncStream { continuation in
            let task = Task.detached(priority: .userInitiated) {
                walk(root, below: path, sidecar: sidecar) { continuation.yield($0) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    public static func everything(_ root: MediaRoot, below path: String, sidecar: String) -> [MediaFile] {
        var found: [MediaFile] = []
        walk(root, below: path, sidecar: sidecar) { found += $0 }
        return found
    }

    public static func walk(_ root: MediaRoot, below path: String, sidecar: String, deliver: ([MediaFile]) -> Void) {
        let start = root.url(of: path)
        guard let walk = FileManager.default.enumerator(at: start, includingPropertiesForKeys: keys,
                                                        options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return }
        var pending: [MediaFile] = []
        var size = firstBatch
        while !Task.isCancelled, let url = walk.nextObject() as? URL {
            guard case .file(let file) = entry(url, root: root, sidecar: sidecar) else { continue }
            pending.append(file)
            if pending.count >= size {
                deliver(pending)
                pending = []
                size = batch
            }
        }
        if !pending.isEmpty { deliver(pending) }
    }

    public static func entry(_ url: URL, root: MediaRoot, sidecar: String) -> MediaEntry {
        guard let relative = root.relative(url.standardizedFileURL.path) ?? root.relative(url.resolvingSymlinksInPath().path),
              !relative.isEmpty else { return .skipped }
        let name = url.lastPathComponent
        guard !name.hasPrefix("."), relative != sidecar else { return .skipped }
        guard FileManager.default.fileExists(atPath: url.path) else { return .missing }
        guard let values = try? url.resourceValues(forKeys: Set(keys)) else { return .missing }
        if values.isHidden == true || values.isPackage == true { return .skipped }
        if values.isDirectory == true { return .folder }
        let folder = MediaListEngine.parent(of: relative) ?? ""
        if folder.split(separator: Character(MediaListEngine.separator)).contains(where: { $0.hasPrefix(".") }) { return .skipped }
        let cloud = values.isUbiquitousItem == true && values.ubiquitousItemDownloadingStatus == .notDownloaded
        return .file(MediaFile(id: relative, url: url, name: name, folder: folder, kind: MediaKind(type: values.contentType),
                               size: values.fileSize, created: values.creationDate, modified: values.contentModificationDate, cloud: cloud,
                               identity: values.fileIdentifier))
    }

    public static func insidePackage(_ relative: String, root: MediaRoot) -> Bool {
        MediaListEngine.ancestors(of: relative).contains { folder in
            (try? root.url(of: folder).resourceValues(forKeys: [.isPackageKey]))?.isPackage == true
        }
    }

    public static func download(_ url: URL) {
        try? FileManager.default.startDownloadingUbiquitousItem(at: url)
    }
}
