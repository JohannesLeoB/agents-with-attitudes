import Foundation

public struct ContainerMoveReport: Equatable, Sendable {
    public var copied: [String] = []
    public var kept: [String] = []
    public var replaced: [String] = []
    public var settings = 0
    public var ran = false
}

public enum ContainerMoveStore {
    static let markerName = ".aus-dem-container-2"
    static let firstMarkerName = ".aus-dem-container"

    public static var sandboxed: Bool { ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil }

    @discardableResult
    public static func run() -> ContainerMoveReport {
        guard !sandboxed, !AppIdentity.isProbe, let bundleID = Bundle.main.bundleIdentifier else { return ContainerMoveReport() }
        return run(bundleID: bundleID, home: FileManager.default.homeDirectoryForCurrentUser, defaults: .standard)
    }

    static func run(bundleID: String, home: URL, defaults: UserDefaults) -> ContainerMoveReport {
        var report = ContainerMoveReport()
        let files = FileManager.default
        let support = home.appendingPathComponent("Library/Application Support", isDirectory: true)
        let own = support.appendingPathComponent(AppIdentity.name, isDirectory: true)
        let marker = own.appendingPathComponent(markerName)
        guard !files.fileExists(atPath: marker.path) else { return report }
        let since = (try? own.appendingPathComponent(firstMarkerName).resourceValues(forKeys: [.creationDateKey]))?.creationDate
        let aside = own.appendingPathComponent("Entfernt-" + String(Int(Date().timeIntervalSince1970)), isDirectory: true)
        let container = home.appendingPathComponent("Library/Containers/\(bundleID)/Data/Library", isDirectory: true)
        let oldSupport = container.appendingPathComponent("Application Support", isDirectory: true)
        try? files.createDirectory(at: support, withIntermediateDirectories: true)
        for name in (try? files.contentsOfDirectory(atPath: oldSupport.path)) ?? [] where !name.hasPrefix(".") {
            merge(oldSupport.appendingPathComponent(name), into: support.appendingPathComponent(name), path: name,
                  since: since, aside: aside, report: &report)
        }
        let plist = container.appendingPathComponent("Preferences/\(bundleID).plist")
        if let old = NSDictionary(contentsOf: plist) as? [String: Any] {
            for (key, value) in old where defaults.object(forKey: key) == nil {
                defaults.set(value, forKey: key)
                report.settings += 1
            }
        }
        report.ran = true
        try? files.createDirectory(at: marker.deletingLastPathComponent(), withIntermediateDirectories: true)
        let line = "kopiert: \(report.copied.joined(separator: ", "))\nersetzt: \(report.replaced.joined(separator: ", "))\nbehalten: \(report.kept.joined(separator: ", "))\neinstellungen: \(report.settings)\n"
        try? line.write(to: marker, atomically: true, encoding: .utf8)
        return report
    }

    private static func merge(_ source: URL, into target: URL, path: String, since: Date?, aside: URL, report: inout ContainerMoveReport) {
        let files = FileManager.default
        let values = try? source.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey])
        if values?.isSymbolicLink == true { return }
        guard files.fileExists(atPath: target.path) else {
            if (try? files.copyItem(at: source, to: target)) != nil { report.copied.append(path) }
            return
        }
        let targetIsFolder = (try? target.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
        if values?.isDirectory == true, targetIsFolder {
            for name in (try? files.contentsOfDirectory(atPath: source.path)) ?? [] {
                merge(source.appendingPathComponent(name), into: target.appendingPathComponent(name), path: path + "/" + name,
                      since: since, aside: aside, report: &report)
            }
            return
        }
        let created = (try? target.resourceValues(forKeys: [.creationDateKey]))?.creationDate
        guard let since, let created, created >= since else {
            report.kept.append(path)
            return
        }
        let parked = aside.appendingPathComponent(path)
        try? files.createDirectory(at: parked.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard (try? files.moveItem(at: target, to: parked)) != nil else {
            report.kept.append(path)
            return
        }
        if (try? files.copyItem(at: source, to: target)) != nil { report.replaced.append(path) }
        for suffix in ["-wal", "-shm", "-journal"] {
            let partner = URL(fileURLWithPath: target.path + suffix)
            guard files.fileExists(atPath: partner.path), !files.fileExists(atPath: source.path + suffix) else { continue }
            let born = (try? partner.resourceValues(forKeys: [.creationDateKey]))?.creationDate
            guard let born, born >= since else { continue }
            try? files.moveItem(at: partner, to: URL(fileURLWithPath: parked.path + suffix))
            report.replaced.append(path + suffix)
        }
    }
}
