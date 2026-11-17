import Foundation

public final class DiagnosticsStore: DiagnosticsPort, @unchecked Sendable {
    private let url: URL
    private let limitBytes: Int
    private let session: String
    private let lock = NSLock()
    private var enabled: Bool

    private static let idPattern = "^[a-z0-9_.-]{1,48}$"
    private static let codePattern = "^[A-Za-z0-9_.:-]{1,64}$"

    public init(url: URL, limitBytes: Int = 262_144, enabled: Bool = true,
                session: String = String(UUID().uuidString.prefix(8)).lowercased()) {
        self.url = url
        self.limitBytes = max(1_024, limitBytes)
        self.enabled = enabled
        self.session = session
    }

    public var isEnabled: Bool { lock.withLock { enabled } }

    public func setEnabled(_ value: Bool) {
        lock.withLock { enabled = value }
    }

    public func record(_ kind: DiagnosticEvent.Kind, _ id: String, code: String?) {
        guard id.range(of: Self.idPattern, options: .regularExpression) != nil else { return }
        if let code, code.range(of: Self.codePattern, options: .regularExpression) == nil { return }
        lock.withLock {
            guard enabled else { return }
            let event = DiagnosticEvent(time: Date(), session: session, kind: kind, id: id, code: code)
            guard var line = try? Self.encoder().encode(event) else { return }
            line.append(0x0A)
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                if !FileManager.default.fileExists(atPath: url.path) { try Data().write(to: url) }
                let handle = try FileHandle(forWritingTo: url)
                defer { try? handle.close() }
                try handle.seekToEnd()
                try handle.write(contentsOf: line)
                if (try handle.offset()) > UInt64(limitBytes) { trim() }
            } catch {
                return
            }
        }
    }

    public func events() -> [DiagnosticEvent] {
        lock.withLock { readAll() }
    }

    public var count: Int { events().count }

    public func clear() {
        lock.withLock { try? FileManager.default.removeItem(at: url) }
    }

    public func export(to destination: URL) throws {
        try lock.withLock {
            let data = (try? Data(contentsOf: url)) ?? Data()
            try data.write(to: destination)
        }
    }

    private func readAll() -> [DiagnosticEvent] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = Self.decoder()
        return data.split(separator: 0x0A).compactMap { try? decoder.decode(DiagnosticEvent.self, from: Data($0)) }
    }

    private func trim() {
        let kept = readAll().suffix(readAll().count / 2)
        let encoder = Self.encoder()
        var data = Data()
        for event in kept {
            if let line = try? encoder.encode(event) {
                data.append(line)
                data.append(0x0A)
            }
        }
        try? data.write(to: url)
    }

    private static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    private static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
