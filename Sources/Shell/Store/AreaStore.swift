import Foundation

public struct AreaStore: Sendable {
    public let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public var url: URL { folder.appendingPathComponent("areas.json") }

    public var areasFolder: URL { folder.appendingPathComponent("areas", isDirectory: true) }

    public func load() -> [AreaRecord] {
        read()?.areas.compactMap(\.record) ?? []
    }

    public func retired() -> [String] {
        read()?.retired ?? []
    }

    @discardableResult
    public func save(_ records: [AreaRecord]) -> Bool {
        write(Book(areas: records.map(Slot.init), retired: read()?.retired))
    }

    @discardableResult
    public func save(retired: [String]) -> Bool {
        let stored = read()
        return write(Book(areas: stored?.areas.filter { $0.record != nil } ?? [], retired: retired.isEmpty ? nil : retired))
    }

    private func read() -> Book? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? Self.decoder.decode(Book.self, from: data)
    }

    private var intact: Bool {
        guard FileManager.default.fileExists(atPath: url.path) else { return true }
        guard let book = read() else { return false }
        return book.areas.allSatisfy { $0.record != nil }
    }

    private func write(_ book: Book) -> Bool {
        guard intact || backUp() else { return false }
        guard let data = try? Self.encoder.encode(book) else { return false }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    private func backUp() -> Bool {
        let stamp = String(Int(Date().timeIntervalSince1970))
        var target = folder.appendingPathComponent("areas.json.kaputt-" + stamp)
        var round = 1
        while FileManager.default.fileExists(atPath: target.path) {
            round += 1
            target = folder.appendingPathComponent("areas.json.kaputt-" + stamp + "-" + String(round))
        }
        return (try? FileManager.default.copyItem(at: url, to: target)) != nil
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
        let retired: [String]?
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
