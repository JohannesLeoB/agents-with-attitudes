import Foundation

public enum StockFileKind: Sendable, Equatable {
    case proposal
    case list

    var folderName: String { self == .proposal ? "Vorschlaege" : "Listen" }
}

public protocol StockFilePort: Sendable {
    func save(_ content: String, name: String, kind: StockFileKind) throws -> URL
}

public struct StockFileStore: StockFilePort {
    private let root: URL
    private let clock: @Sendable () -> Date

    public init(root: URL, clock: @escaping @Sendable () -> Date = { Date() }) {
        self.root = root
        self.clock = clock
    }

    public func folder(for kind: StockFileKind) -> URL {
        root.appendingPathComponent(kind.folderName, isDirectory: true)
    }

    static func safeName(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let mapped = raw.lowercased().unicodeScalars.map { allowed.contains($0) ? String($0) : "-" }.joined()
        let parts = mapped.split(separator: "-", omittingEmptySubsequences: true)
        let core = parts.joined(separator: "-")
        return core.isEmpty ? "datei" : String(core.prefix(60))
    }

    public func save(_ content: String, name: String, kind: StockFileKind) throws -> URL {
        let directory = folder(for: kind)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let base = "\(formatter.string(from: clock()))_\(Self.safeName(name))"
        var url = directory.appendingPathComponent(base + ".csv")
        var counter = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = directory.appendingPathComponent("\(base)-\(counter).csv")
            counter += 1
        }
        try Data(("\u{FEFF}" + content + "\n").utf8).write(to: url)
        return url
    }
}
