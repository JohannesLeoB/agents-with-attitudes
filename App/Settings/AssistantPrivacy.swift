import Assistant
import Observation

@MainActor
@Observable
final class AssistantPrivacy {
    private(set) var settings: PrivacySettings
    private(set) var readable: Bool

    @ObservationIgnored private let store: PrivacyStore

    init(store: PrivacyStore) {
        self.store = store
        (settings, readable) = store.current()
    }

    func shares(_ category: PrivacyCategory) -> Bool { settings.shares(category) }

    func set(_ category: PrivacyCategory, shares: Bool) throws {
        var next = settings
        if shares { next.disabled.remove(category) } else { next.disabled.insert(category) }
        try store.save(next)
        settings = next
        readable = true
    }
}
