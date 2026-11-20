import Foundation

public struct AreaStore: Sendable {
    public let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public var url: URL { folder.appendingPathComponent("areas.json") }

    public var areasFolder: URL { folder.appendingPathComponent("areas", isDirectory: true) }

    public func load() throws -> (records: [AreaRecord], dropped: Int) {
        guard FileManager.default.fileExists(atPath: url.path) else { return ([], 0) }
        let data = try Data(contentsOf: url)
        let slots = try Self.decoder.decode(Book.self, from: data).areas
        let records = slots.compactMap(\.record)
        return (records, slots.count - records.count)
    }

    public var droppedFailure: CocoaError { CocoaError(.fileReadCorruptFile, userInfo: [NSFilePathErrorKey: url.path]) }

    public func save(_ records: [AreaRecord]) throws {
        let data = try Self.encoder.encode(Book(areas: records.map(Slot.init)))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private struct Book: Codable {
        let areas: [Slot]
    }

    private struct Slot: Codable {
        let record: AreaRecord?

        init(_ record: AreaRecord) {
            self.record = record
        }

        init(from decoder: Decoder) throws {
            record = try? AreaRecord(from: decoder)
        }

        func encode(to encoder: Encoder) throws {
            try record?.encode(to: encoder)
        }
    }
}
