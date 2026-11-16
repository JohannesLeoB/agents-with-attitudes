import Foundation

public struct ContainerMoveReport: Equatable, Sendable {
    public var copied: [String] = []
    public var kept: [String] = []
    public var settings = 0
    public var ran = false
}

public enum ContainerMoveStore {
    static let markerName = ".aus-dem-container"

    public static var sandboxed: Bool { ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil }

    @discardableResult
    public static func run() -> ContainerMoveReport {
        guard !sandboxed, let bundleID = Bundle.main.bundleIdentifier else { return ContainerMoveReport() }
        return run(bundleID: bundleID, home: FileManager.default.homeDirectoryForCurrentUser, defaults: .standard)
    }

    static func run(bundleID: String, home: URL, defaults: UserDefaults) -> ContainerMoveReport {
        var report = ContainerMoveReport()
        let files = FileManager.default
        let support = home.appendingPathComponent("Library/Application Support", isDirectory: true)
        let marker = support.appendingPathComponent(AppIdentity.name, isDirectory: true).appendingPathComponent(markerName)
        guard !files.fileExists(atPath: marker.path) else { return report }
        let container = home.appendingPathComponent("Library/Containers/\(bundleID)/Data/Library", isDirectory: true)
        let oldSupport = container.appendingPathComponent("Application Support", isDirectory: true)
        try? files.createDirectory(at: support, withIntermediateDirectories: true)
        for name in (try? files.contentsOfDirectory(atPath: oldSupport.path)) ?? [] where !name.hasPrefix(".") {
            let target = support.appendingPathComponent(name)
            if files.fileExists(atPath: target.path) {
                report.kept.append(name)
                continue
            }
            if (try? files.copyItem(at: oldSupport.appendingPathComponent(name), to: target)) != nil { report.copied.append(name) }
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
        let line = "kopiert: \(report.copied.joined(separator: ", "))\nbehalten: \(report.kept.joined(separator: ", "))\neinstellungen: \(report.settings)\n"
        try? line.write(to: marker, atomically: true, encoding: .utf8)
        return report
    }
}
