import Foundation

public struct ContainerMoveReport: Equatable, Sendable {
    public var copied: [String] = []
    public var kept: [String] = []
    public var replaced: [String] = []
    public var failed: [String] = []
    public var settings = 0
    public var ran = false
}

public enum ContainerMoveStore {
    static let markerName = ".aus-dem-container-2"
    static let firstMarkerName = ".aus-dem-container"

    @discardableResult
    public static func run() -> ContainerMoveReport {
        guard let bundleID = Bundle.main.bundleIdentifier else { return ContainerMoveReport() }
        return run(bundleID: bundleID, home: FileManager.default.homeDirectoryForCurrentUser, defaults: .standard)
    }

    static func run(bundleID: String, home: URL, defaults: UserDefaults) -> ContainerMoveReport {
        var report = ContainerMoveReport()
        let files = FileManager.default
        let support = home.appendingPathComponent("Library/Application Support", isDirectory: true)
        let own = support.appendingPathComponent(AppIdentity.folder, isDirectory: true)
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
        let line = "kopiert: \(report.copied.joined(separator: ", "))\nersetzt: \(report.replaced.joined(separator: ", "))\nbehalten: \(report.kept.joined(separator: ", "))\nfehlgeschlagen: \(report.failed.joined(separator: ", "))\neinstellungen: \(report.settings)\n"
        try? line.write(to: marker, atomically: true, encoding: .utf8)
        return report
    }

    private static func merge(_ source: URL, into target: URL, path: String, since: Date?, aside: URL, report: inout ContainerMoveReport) {
        let files = FileManager.default
        let values = try? source.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey])
        if values?.isSymbolicLink == true { return }
        guard files.fileExists(atPath: target.path) else {
            if (try? files.copyItem(at: source, to: target)) != nil { report.copied.append(path) } else { report.failed.append(path) }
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
        let fresh = target.deletingLastPathComponent().appendingPathComponent("." + target.lastPathComponent + ".neu")
        try? files.removeItem(at: fresh)
        do {
            try files.copyItem(at: source, to: fresh)
        } catch {
            try? files.removeItem(at: fresh)
            report.failed.append(path)
            return
        }
        do {
            try files.createDirectory(at: parked.deletingLastPathComponent(), withIntermediateDirectories: true)
            try files.moveItem(at: target, to: parked)
        } catch {
            try? files.removeItem(at: fresh)
            report.kept.append(path)
            return
        }
        var partners: [String] = []
        do {
            for suffix in ["-wal", "-shm", "-journal"] {
                let partner = URL(fileURLWithPath: target.path + suffix)
                guard files.fileExists(atPath: partner.path), !files.fileExists(atPath: source.path + suffix) else { continue }
                try files.moveItem(at: partner, to: URL(fileURLWithPath: parked.path + suffix))
                partners.append(suffix)
            }
            try files.moveItem(at: fresh, to: target)
        } catch {
            restore(parked, to: target, partners: partners)
            try? files.removeItem(at: fresh)
            report.failed.append(path)
            return
        }
        report.replaced.append(path)
        report.replaced += partners.map { path + $0 }
    }

    private static func restore(_ parked: URL, to target: URL, partners: [String]) {
        let files = FileManager.default
        for suffix in [""] + partners {
            do {
                try files.moveItem(at: URL(fileURLWithPath: parked.path + suffix), to: URL(fileURLWithPath: target.path + suffix))
            } catch {
                Log.failure("ContainerMoveRestore", detail: String(describing: error))
            }
        }
    }
}
