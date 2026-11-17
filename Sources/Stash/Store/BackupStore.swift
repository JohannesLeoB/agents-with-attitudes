import Foundation

enum BackupStore {
    static let schema = 2

    static func protect(_ url: URL, intact: (Data) -> Bool) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path) else { return true }
        if let data = try? Data(contentsOf: url), intact(data) { return true }
        let aside = url.deletingLastPathComponent()
            .appendingPathComponent(url.lastPathComponent + ".kaputt-" + String(Int(Date().timeIntervalSince1970)))
        if FileManager.default.fileExists(atPath: aside.path) { return true }
        return (try? FileManager.default.copyItem(at: url, to: aside)) != nil
    }

    static func folder(in root: URL) -> URL { root.appendingPathComponent("Sicherung", isDirectory: true) }

    static func marker(for store: URL, in root: URL) -> URL {
        folder(in: root).appendingPathComponent("schema-\(schema)-" + store.lastPathComponent)
    }

    static func secure(store: URL, in root: URL, at date: Date = Date()) throws {
        let files = FileManager.default
        let marker = marker(for: store, in: root)
        guard !files.fileExists(atPath: marker.path) else { return }
        try files.createDirectory(at: folder(in: root), withIntermediateDirectories: true)
        if files.fileExists(atPath: store.path) {
            let target = folder(in: root).appendingPathComponent(store.lastPathComponent + "-" + String(Int(date.timeIntervalSince1970)), isDirectory: true)
            try files.createDirectory(at: target, withIntermediateDirectories: true)
            for suffix in ["", "-wal", "-shm"] {
                let source = URL(fileURLWithPath: store.path + suffix)
                let copy = target.appendingPathComponent(store.lastPathComponent + suffix)
                guard files.fileExists(atPath: source.path), !files.fileExists(atPath: copy.path) else { continue }
                try files.copyItem(at: source, to: copy)
            }
        }
        try Data().write(to: marker, options: .atomic)
    }
}
