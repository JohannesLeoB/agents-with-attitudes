import Core
import Foundation

public struct StockFileStore: StockFilePort {
    private let root: @Sendable () async -> URL
    private let clock: @Sendable () -> Date

    public init(root: @escaping @Sendable () async -> URL, clock: @escaping @Sendable () -> Date = { Date() }) {
        self.root = root
        self.clock = clock
    }

    public func folder(for kind: StockFileKind) async -> URL {
        await root().appendingPathComponent(kind.folderName, isDirectory: true)
    }

    static let nameLimit = 60

    public func save(_ content: String, name: String, kind: StockFileKind) async throws -> URL {
        let directory = await folder(for: kind)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let safe = FileName.slug(name, limit: Self.nameLimit)
        let base = safe.isEmpty ? formatter.string(from: clock()) : "\(formatter.string(from: clock()))_\(safe)"
        let url = directory.appendingPathComponent(FileName.unique(base, ext: "csv", separator: "-") {
            FileManager.default.fileExists(atPath: directory.appendingPathComponent($0).path)
        })
        try Data(("\u{FEFF}" + content + "\n").utf8).write(to: url)
        return url
    }
}
