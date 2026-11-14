import Compression
import Foundation

enum CRC32 {
    private static let table: [UInt32] = (0..<256).map { index in
        var value = UInt32(index)
        for _ in 0..<8 { value = value & 1 == 1 ? 0xEDB88320 ^ (value >> 1) : value >> 1 }
        return value
    }

    static func checksum(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        for byte in data { crc = table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8) }
        return crc ^ 0xFFFFFFFF
    }
}

struct ZipArchive {
    enum Failure: Error, Equatable {
        case notAnArchive
        case unsupported(String)
        case tooLarge
        case corrupt(String)
    }

    struct Entry: Equatable {
        let name: String
        let method: UInt16
        let crc: UInt32
        let compressedSize: Int
        let size: Int
        let offset: Int

        var isDirectory: Bool { name.hasSuffix("/") }
    }

    static let maxEntries = 5_000
    static let maxEntrySize = 100_000_000
    static let maxTotalSize = 1_000_000_000

    let data: Data
    let entries: [Entry]

    init(data: Data) throws {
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

    init(url: URL) throws {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { throw Failure.notAnArchive }
        try self.init(data: data)
    }

    func contents(of entry: Entry) throws -> Data {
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
        guard result.count == entry.size, CRC32.checksum(result) == entry.crc else { throw Failure.corrupt(entry.name) }
        return result
    }

    static func safeName(_ name: String) -> String? {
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

enum ZipImport {
    static let allowed: Set<String> = ["csv", "txt", "json", "png", "jpg", "jpeg", "heic"]

    struct Expanded {
        let urls: [URL]
        let folder: URL?
        let skipped: Int

        func cleanup() {
            if let folder { try? FileManager.default.removeItem(at: folder) }
        }
    }

    static func expand(_ urls: [URL], in base: URL = FileManager.default.temporaryDirectory) throws -> Expanded {
        guard urls.contains(where: { $0.pathExtension.lowercased() == "zip" }) else { return Expanded(urls: urls, folder: nil, skipped: 0) }
        let folder = base.appendingPathComponent("stash-zip-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var result: [URL] = []
        var seen = Set<String>()
        var skipped = 0
        do {
            for url in urls {
                guard url.pathExtension.lowercased() == "zip" else { result.append(url); continue }
                let archive = try ZipArchive(url: url)
                for entry in archive.entries where !entry.isDirectory {
                    guard let name = ZipArchive.safeName(entry.name),
                          allowed.contains((name as NSString).pathExtension.lowercased()), seen.insert(name).inserted else {
                        skipped += 1
                        continue
                    }
                    let target = folder.appendingPathComponent(name)
                    try archive.contents(of: entry).write(to: target)
                    result.append(target)
                }
            }
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
        return Expanded(urls: result, folder: folder, skipped: skipped)
    }
}
