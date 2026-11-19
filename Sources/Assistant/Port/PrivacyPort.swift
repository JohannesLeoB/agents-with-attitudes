import Foundation

public protocol PrivacyPort: Sendable {
    func load() throws -> PrivacySettings
}

extension PrivacyPort {
    public func current() -> (settings: PrivacySettings, readable: Bool) {
        do {
            return (try load(), true)
        } catch {
            return (.closed, false)
        }
    }
}
