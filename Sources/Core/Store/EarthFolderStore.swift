import Foundation

public enum EarthFolderStore {
    public static let inbox = "Eingang"
    public static let cassettes = "Kassetten"
    public static let outbox = "Ausgang"
    public static let datasets = "Datensätze"
    public static let protocols = "Protokoll"
    public static let assistant = "Assistent"
    public static let rooms = [inbox, cassettes, "Projekte", "Vorlagen", outbox, "Wissen", datasets, protocols, assistant]
    static let key = "alfa.earth.path"

    public static func folder(defaults: UserDefaults = .standard, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        if let path = defaults.string(forKey: key), !path.isEmpty { return URL(fileURLWithPath: path, isDirectory: true) }
        return home.appendingPathComponent("alfa_earth", isDirectory: true)
    }

    public static func choose(_ url: URL, defaults: UserDefaults = .standard) {
        defaults.set(url.path, forKey: key)
        prepare(url)
    }

    public static func lend(_ url: URL, defaults: UserDefaults = .standard) {
        var domain = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        domain[key] = url.path
        defaults.setVolatileDomain(domain, forName: UserDefaults.argumentDomain)
    }

    @discardableResult
    public static func prepare(_ url: URL) -> URL {
        for room in rooms {
            try? FileManager.default.createDirectory(at: url.appendingPathComponent(room, isDirectory: true), withIntermediateDirectories: true)
        }
        return url
    }

    public static func room(_ name: String, defaults: UserDefaults = .standard) -> URL {
        folder(defaults: defaults).appendingPathComponent(name, isDirectory: true)
    }
}
