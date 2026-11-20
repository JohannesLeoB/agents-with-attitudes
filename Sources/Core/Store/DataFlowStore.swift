import Foundation

public final class DataFlowStore: Sendable {
    public static let recorded = Notification.Name("alfa.dataflow.recorded")
    public static let lost = Notification.Name("alfa.dataflow.lost")
    public static let entryKey = "entry"
    public static let prefix = "datenstrom-"
    public static let page = 100
    public static let shared = DataFlowStore()

    private static let clock = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private let place: @Sendable () -> URL
    private let queue = DispatchQueue(label: "alfa.dataflow", qos: .utility)

    public init(place: @escaping @Sendable () -> URL = { EarthFolderStore.room(EarthFolderStore.protocols) }) {
        self.place = place
    }

    public var folder: URL { place() }

    public func record(_ entry: DataFlowEntry) {
        let folder = place()
        queue.async {
            do {
                try Self.append(entry, in: folder)
                DispatchQueue.main.async { NotificationCenter.default.post(name: Self.recorded, object: nil, userInfo: [Self.entryKey: entry]) }
            } catch {
                Log.failure("DataFlowUnrecorded", detail: String(describing: error))
                DispatchQueue.main.async { NotificationCenter.default.post(name: Self.lost, object: nil) }
            }
        }
    }

    public func entries() -> [DataFlowEntry] {
        let folder = place()
        return queue.sync { Self.read(in: folder) }
    }

    public func entry(_ id: String) -> DataFlowEntry? {
        entries().first { $0.id == id }
    }

    public static func file(for date: Date, in folder: URL) -> URL {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: date)
        let name = String(format: "%@%04d-%02d.jsonl", prefix, parts.year ?? 0, parts.month ?? 0)
        return folder.appendingPathComponent(name)
    }

    private static func append(_ entry: DataFlowEntry, in folder: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var value = encoder.singleValueContainer()
            try value.encode(clock.format(date))
        }
        var line = try encoder.encode(entry)
        line.append(Data("\n".utf8))
        let file = file(for: entry.at, in: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard FileManager.default.fileExists(atPath: file.path) else {
            try line.write(to: file, options: .atomic)
            return
        }
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: line)
    }

    private static func read(in folder: URL) -> [DataFlowEntry] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = (try? clock.parse(text)) ?? (try? Date.ISO8601FormatStyle().parse(text)) { return date }
            throw DecodingError.dataCorrupted(DecodingError.Context(codingPath: decoder.codingPath, debugDescription: text))
        }
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        var found: [DataFlowEntry] = []
        for file in files where file.lastPathComponent.hasPrefix(prefix) && file.pathExtension == "jsonl" {
            guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
            for line in text.split(separator: "\n").reversed() {
                if let entry = try? decoder.decode(DataFlowEntry.self, from: Data(line.utf8)) { found.append(entry) }
            }
        }
        return found.sorted { $0.at > $1.at }
    }
}
