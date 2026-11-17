import Foundation
import Observation

@MainActor
@Observable
public final class ReleaseNoteState {
    public let notes: [ReleaseNote]
    public let build: Int
    public private(set) var open = false
    private var since = 0
    @ObservationIgnored private let store: ReleaseNoteStore

    public init(store: ReleaseNoteStore) {
        self.store = store
        notes = store.notes()
        build = store.build
    }

    public var current: ReleaseNote? {
        notes.first { $0.build == build }
    }

    public var shown: [ReleaseNote] {
        guard current != nil else { return notes }
        return notes.filter { $0.build <= build && $0.build > since }
    }

    public func launch() {
        guard current != nil, store.seen != build else { return }
        since = min(store.seen, build - 1)
        open = true
    }

    public func show() {
        since = 0
        open = true
    }

    public func dismiss() {
        open = false
        if current != nil { store.markSeen(build) }
    }
}
