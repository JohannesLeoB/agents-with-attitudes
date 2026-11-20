import Compression
import Foundation

public struct ZipArchive {
    public enum Failure: Error, Equatable {
        case notAnArchive
        case unsupported(String)
        case tooLarge
        case corrupt(String)

        public var key: String {
            switch self {
            case .notAnArchive: "stash.zip.notAnArchive"
            case .unsupported: "stash.zip.unsupported"
            case .tooLarge: "stash.zip.tooLarge"
            case .corrupt: "stash.zip.corrupt"
            }
        }
    }

    public struct Entry: Equatable {
        public let name: String
        public let method: UInt16
        public let crc: UInt32
        public let compressedSize: Int
        public let size: Int
        public let offset: Int

        public var isDirectory: Bool { name.hasSuffix("/") }
    }

    public static let maxEntries = 5_000
    public static let maxEntrySize = 100_000_000
    public static let maxTotalSize = 1_000_000_000

    public let data: Data
    public let entries: [Entry]

    public init(data: Data) throws {
        self.data = data
        guard data.count >= 22, let eocd = Self.findEnd(data) else { throw Failure.notAnArchive }
        let count = Int(Self.u16(data, eocd + 10))
        let directorySize = Int(Self.u32(data, eocd + 12))
        let directoryOffset = Int(Self.u32(data, eocd + 16))
        if count == 0xFFFF || directorySize == 0xFFFFFFFF || directoryOffset == 0xFFFFFFFF { throw Failure.unsupported("zip64") }
        guard count <= Self.maxEntries else { throw Failure.tooLarge }
        guard directoryOffset >= 0, directoryOffset + directorySize <= data.count else { throw Failure.corrupt("directory") }

        var position = directoryOffset
        var found: [Entry] = []
        var total = 0
        for _ in 0..<count {
            guard position + 46 <= data.count, Self.u32(data, position) == 0x02014b50 else { throw Failure.corrupt("entry") }
            let flags = Self.u16(data, position + 8)
            let method = Self.u16(data, position + 10)
            let crc = Self.u32(data, position + 16)
            let compressed = Int(Self.u32(data, position + 20))
            let size = Int(Self.u32(data, position + 24))
            let nameLength = Int(Self.u16(data, position + 28))
            let extraLength = Int(Self.u16(data, position + 30))
            let commentLength = Int(Self.u16(data, position + 32))
            let offset = Int(Self.u32(data, position + 42))
            guard position + 46 + nameLength <= data.count else { throw Failure.corrupt("name") }
            if flags & 1 == 1 { throw Failure.unsupported("encrypted") }
            if compressed == 0xFFFFFFFF || size == 0xFFFFFFFF { throw Failure.unsupported("zip64") }
            let name = String(decoding: data[(position + 46)..<(position + 46 + nameLength)], as: UTF8.self)
            guard size <= Self.maxEntrySize else { throw Failure.tooLarge }
            total += size
            guard total <= Self.maxTotalSize else { throw Failure.tooLarge }
            found.append(Entry(name: name, method: method, crc: crc, compressedSize: compressed, size: size, offset: offset))
            position += 46 + nameLength + extraLength + commentLength
        }
        entries = found
    }

    public init(url: URL) throws {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { throw Failure.notAnArchive }
        try self.init(data: data)
    }

    public func contents(of entry: Entry) throws -> Data {
        let base = entry.offset
        guard base >= 0, base + 30 <= data.count, Self.u32(data, base) == 0x04034b50 else { throw Failure.corrupt(entry.name) }
        let nameLength = Int(Self.u16(data, base + 26))
        let extraLength = Int(Self.u16(data, base + 28))
        let start = base + 30 + nameLength + extraLength
        guard start >= 0, start + entry.compressedSize <= data.count else { throw Failure.corrupt(entry.name) }
        let raw = data.subdata(in: start..<(start + entry.compressedSize))
        let result: Data
        switch entry.method {
        case 0:
            result = raw
        case 8:
            result = try Self.inflate(raw, size: entry.size, name: entry.name)
        default:
            throw Failure.unsupported("method \(entry.method)")
        }
        guard result.count == entry.size, ZipChecksum.checksum(result) == entry.crc else { throw Failure.corrupt(entry.name) }
        return result
    }

    public static func safeName(_ name: String) -> String? {
        if name.hasSuffix("/") || name.hasPrefix("/") || name.contains("\\") { return nil }
        let parts = name.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        guard let last = parts.last, !parts.contains(".."), !parts.contains("__MACOSX"), !last.hasPrefix("."), !last.isEmpty else { return nil }
        return last
    }

    private static func inflate(_ raw: Data, size: Int, name: String) throws -> Data {
        if size == 0 { return Data() }
        var output = Data(count: size)
        let written = output.withUnsafeMutableBytes { destination in
            raw.withUnsafeBytes { source in
                compression_decode_buffer(destination.bindMemory(to: UInt8.self).baseAddress!, size,
                                          source.bindMemory(to: UInt8.self).baseAddress!, raw.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written == size else { throw Failure.corrupt(name) }
        return output
    }

    private static func findEnd(_ data: Data) -> Int? {
        let lowest = max(0, data.count - 22 - 65_535)
        var position = data.count - 22
        while position >= lowest {
            if u32(data, position) == 0x06054b50 { return position }
            position -= 1
        }
        return nil
    }

    private static func u16(_ data: Data, _ offset: Int) -> UInt16 {
        let base = data.startIndex + offset
        return UInt16(data[base]) | UInt16(data[base + 1]) << 8
    }

    private static func u32(_ data: Data, _ offset: Int) -> UInt32 {
        let base = data.startIndex + offset
        return UInt32(data[base]) | UInt32(data[base + 1]) << 8 | UInt32(data[base + 2]) << 16 | UInt32(data[base + 3]) << 24
    }
}
