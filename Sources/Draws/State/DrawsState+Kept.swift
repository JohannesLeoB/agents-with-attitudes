import Core
import Foundation

extension DrawsState {
    func readKept<Value: Codable>(_ type: Value.Type, at url: URL?, shared: Bool = false) -> Value? {
        guard let url else { return nil }
        switch KeptFileStore.read(type, at: url) {
        case .read(let value):
            if let raw = try? Data(contentsOf: url) { unknown[Self.fileKey(url)] = Self.unknown(in: raw, read: value) }
            return value
        case .missing:
            return nil
        case .unreadable:
            if shared || KeptFileStore.setAside(url) == nil {
                blockedFiles.insert(url.standardizedFileURL)
                failure = .plan(Self.blockedKey)
            } else {
                failure = .plan(Self.setAsideKey)
            }
            return nil
        }
    }

    @discardableResult
    func writeKept<Value: Encodable>(_ value: Value, to url: URL?, encoder: JSONEncoder = JSONEncoder(), failing key: String) -> Bool {
        guard let url else { return false }
        guard !blockedFiles.contains(url.standardizedFileURL), let encoded = try? encoder.encode(value) else {
            failure = .plan(key)
            return false
        }
        do {
            try KeptFileStore.write(keeping(encoded, for: url), to: url)
            return true
        } catch {
            failure = .plan(key)
            return false
        }
    }

    func keeping(_ encoded: Data, for url: URL) -> Data {
        unknown[Self.fileKey(url)]?.data(encoded) ?? encoded
    }

    func moveKept(from: URL, to: URL) {
        unknown[Self.fileKey(to)] = unknown.removeValue(forKey: Self.fileKey(from))
    }

    static func unknown<Value: Encodable>(in raw: Data, read value: Value) -> UnknownKeys? {
        guard let known = try? JSONEncoder().encode(value) else { return nil }
        return UnknownKeys.found(raw: raw, known: known)
    }

    static func fileKey(_ url: URL) -> String {
        url.standardizedFileURL.path
    }

    static func variantKey(_ project: String, _ letter: String) -> String {
        project + "/" + VariantEngine.path(letter)
    }

    static let setAsideKey = "draws.failure.setAside"
    static let blockedKey = "draws.failure.blocked"
    static let unkeptKey = "draws.failure.unkept"
}
