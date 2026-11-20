import Compression
import Foundation
import zlib

public struct ZipArchive {
    public enum Failure: Error, Equatable, Sendable {
        case notAnArchive
        case unsupported(String)
        case tooLarge
        case corrupt(String)
    }

    public struct File: Equatable, Sendable {
        public var path: String
        public var data: Data

        public init(path: String, data: Data) {
            self.path = path
            self.data = data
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
        guard result.count == entry.size, Self.checksum(result) == entry.crc else { throw Failure.corrupt(entry.name) }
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

    public static func checksum(_ data: Data) -> UInt32 {
        data.withUnsafeBytes { bytes in
            UInt32(crc32(0, bytes.bindMemory(to: Bytef.self).baseAddress, uInt(bytes.count)))
        }
    }

    public static func archive(_ files: [File], at date: Date) throws(Failure) -> Data {
        guard files.count <= Int(UInt16.max) else { throw .tooLarge }
        let stamp = dosStamp(date)
        let limit = Int(UInt32.max)
        var body = Data()
        var directory = Data()
        for file in files {
            let name = Data(file.path.utf8)
            let size = file.data.count
            guard name.count <= Int(UInt16.max), size <= limit, body.count + size + name.count + 30 <= limit else { throw .tooLarge }
            let crc = checksum(file.data)
            let offset = UInt32(body.count)
            body.append(local(name: name, crc: crc, size: UInt32(size), stamp: stamp))
            body.append(file.data)
            directory.append(central(name: name, crc: crc, size: UInt32(size), stamp: stamp, offset: offset))
        }
        guard body.count + directory.count + 22 <= limit else { throw .tooLarge }
        var result = body
        result.append(directory)
        result.append(end(count: UInt16(files.count), size: UInt32(directory.count), offset: UInt32(body.count)))
        return result
    }

    private static func local(name: Data, crc: UInt32, size: UInt32, stamp: (time: UInt16, date: UInt16)) -> Data {
        var data = Data()
        data.put(0x0403_4B50 as UInt32)
        data.put(20 as UInt16)
        data.put(0x0800 as UInt16)
        data.put(0 as UInt16)
        data.put(stamp.time)
        data.put(stamp.date)
        data.put(crc)
        data.put(size)
        data.put(size)
        data.put(UInt16(name.count))
        data.put(0 as UInt16)
        data.append(name)
        return data
    }

    private static func central(name: Data, crc: UInt32, size: UInt32, stamp: (time: UInt16, date: UInt16), offset: UInt32) -> Data {
        var data = Data()
        data.put(0x0201_4B50 as UInt32)
        data.put(20 as UInt16)
        data.put(20 as UInt16)
        data.put(0x0800 as UInt16)
        data.put(0 as UInt16)
        data.put(stamp.time)
        data.put(stamp.date)
        data.put(crc)
        data.put(size)
        data.put(size)
        data.put(UInt16(name.count))
        data.put(0 as UInt16)
        data.put(0 as UInt16)
        data.put(0 as UInt16)
        data.put(0 as UInt16)
        data.put(0 as UInt32)
        data.put(offset)
        data.append(name)
        return data
    }

    private static func end(count: UInt16, size: UInt32, offset: UInt32) -> Data {
        var data = Data()
        data.put(0x0605_4B50 as UInt32)
        data.put(0 as UInt16)
        data.put(0 as UInt16)
        data.put(count)
        data.put(count)
        data.put(size)
        data.put(offset)
        data.put(0 as UInt16)
        return data
    }

    private static func dosStamp(_ date: Date) -> (time: UInt16, date: UInt16) {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let year = max((parts.year ?? 1980) - 1980, 0)
        let day = UInt16(year << 9 | (parts.month ?? 1) << 5 | (parts.day ?? 1))
        let time = UInt16((parts.hour ?? 0) << 11 | (parts.minute ?? 0) << 5 | (parts.second ?? 0) / 2)
        return (time, day)
    }
}

private extension Data {
    mutating func put<Value: FixedWidthInteger>(_ value: Value) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
