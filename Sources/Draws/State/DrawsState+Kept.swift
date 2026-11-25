import Foundation

extension DrawsState {
    func readKept<Value: Decodable>(_ type: Value.Type, at url: URL?, shared: Bool = false) -> Value? {
        guard let url else { return nil }
        switch KeptFileStore.read(type, at: url) {
        case .read(let value):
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
        guard !blockedFiles.contains(url.standardizedFileURL), let data = try? encoder.encode(value) else {
            failure = .plan(key)
            return false
        }
        do {
            try KeptFileStore.write(data, to: url)
            return true
        } catch {
            failure = .plan(key)
            return false
        }
    }

    static let setAsideKey = "draws.failure.setAside"
    static let blockedKey = "draws.failure.blocked"
    static let unkeptKey = "draws.failure.unkept"
}
