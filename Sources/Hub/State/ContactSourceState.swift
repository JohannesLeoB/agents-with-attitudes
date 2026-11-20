import Core
import Design
import Foundation
import Observation

@MainActor @Observable
public final class ContactSourceState {
    public private(set) var feeds: [ContactFeed] = []
    private var switches: [String: Bool] = [:]
    private var cached: [String: [ContactPerson]] = [:]

    @ObservationIgnored private let settings: (any SettingPort)?

    public init(settings: (any SettingPort)? = nil) {
        self.settings = settings
        load(ContactSource.mail.id)
    }

    public func configure(_ next: [ContactFeed]) {
        feeds = next
        for feed in next {
            load(feed.source.id)
            if let stored = try? settings?.value(SettingsKey.contactCache(feed.source.id), as: [ContactPerson].self) {
                cached[feed.source.id] = stored
            }
        }
    }

    public func isOn(_ id: String) -> Bool { switches[id] ?? true }

    public func set(_ id: String, on: Bool) throws {
        let before = switches[id]
        switches[id] = on
        do {
            try settings?.store(on, forKey: SettingsKey.contactSource(id))
        } catch {
            switches[id] = before
            throw error
        }
    }

    public var people: [ContactPerson] {
        ContactMergeEngine.merge(feeds.filter { isOn($0.source.id) }.map { cached[$0.source.id] ?? [] })
    }

    @discardableResult
    public func refresh() async -> Bool {
        var saved = true
        for feed in feeds where isOn(feed.source.id) {
            let fetched: [ContactPerson]
            do {
                fetched = try await feed.port.people()
            } catch {
                Log.failure("ContactsNotFetched", detail: String(describing: error))
                continue
            }
            cached[feed.source.id] = fetched
            do {
                try settings?.store(fetched, forKey: SettingsKey.contactCache(feed.source.id))
            } catch {
                saved = false
            }
        }
        return saved
    }

    private func load(_ id: String) {
        if let stored = try? settings?.value(SettingsKey.contactSource(id), as: Bool.self) { switches[id] = stored }
    }
}
