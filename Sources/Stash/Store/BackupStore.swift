import Foundation

enum BackupStore {
    static func protect(_ url: URL, intact: (Data) -> Bool) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path) else { return true }
        if let data = try? Data(contentsOf: url), intact(data) { return true }
        let aside = url.deletingLastPathComponent()
            .appendingPathComponent(url.lastPathComponent + ".kaputt-" + String(Int(Date().timeIntervalSince1970)))
        if FileManager.default.fileExists(atPath: aside.path) { return true }
        return (try? FileManager.default.copyItem(at: url, to: aside)) != nil
    }
}
