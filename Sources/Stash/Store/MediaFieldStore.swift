import Foundation

public actor MediaFieldStore {
    public let file: URL

    public init(file: URL) {
        self.file = file
    }

    public func read() -> MediaSidecar {
        switch Self.content(of: file) {
        case .missing: return MediaSidecar()
        case .cloud:
            MediaFolderReader.download(file)
            return MediaSidecar(status: .cloud)
        case .unreadable: return MediaSidecar(status: .unreadable)
        case .loaded(let object):
            var fields: [String: MediaFields] = [:]
            for (path, value) in object {
                guard let entry = value as? [String: Any] else { continue }
                let read = MediaFields(json: entry)
                if !read.isEmpty { fields[path] = read }
            }
            return MediaSidecar(fields: fields)
        }
    }

    public func write(_ fields: MediaFields, over old: MediaFields, at path: String) throws(MediaFailure) {
        var object = try loaded()
        var entry = object[path] as? [String: Any] ?? [:]
        var changed = false
        for field in MediaField.allCases where !fields.same(old, in: field) {
            entry[field.rawValue] = fields.value(field)
            changed = true
        }
        guard changed else { return }
        object[path] = entry.isEmpty ? nil : entry
        try store(object)
    }

    public func move(_ moves: [String: String]) throws(MediaFailure) {
        var object = try loaded()
        var changed = false
        for (from, to) in moves where from != to {
            guard let entry = object[from], object[to] == nil else { continue }
            object[to] = entry
            object[from] = nil
            changed = true
        }
        guard changed else { return }
        try store(object)
    }

    private func loaded() throws(MediaFailure) -> [String: Any] {
        switch Self.content(of: file) {
        case .missing: return [:]
        case .cloud:
            MediaFolderReader.download(file)
            throw .sidecarCloud
        case .unreadable: throw .sidecarUnreadable
        case .loaded(let object): return object
        }
    }

    private func store(_ object: [String: Any]) throws(MediaFailure) {
        do {
            let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
            try data.write(to: file, options: .atomic)
        } catch {
            throw .sidecarUnwritable
        }
    }

    public enum Content {
        case missing
        case cloud
        case unreadable
        case loaded([String: Any])
    }

    public static func content(of file: URL) -> Content {
        guard FileManager.default.fileExists(atPath: file.path) else { return .missing }
        let values = try? file.resourceValues(forKeys: [.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey])
        if values?.isUbiquitousItem == true, values?.ubiquitousItemDownloadingStatus == .notDownloaded { return .cloud }
        guard let data = try? Data(contentsOf: file) else { return .unreadable }
        if data.allSatisfy({ $0 == 0x20 || $0 == 0x0A || $0 == 0x0D || $0 == 0x09 }) { return .loaded([:]) }
        guard let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return .unreadable }
        return .loaded(object)
    }
}
