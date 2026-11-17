import Foundation
import Observation

@MainActor
@Observable
public final class ReleaseNoteState {
    public let notes: [ReleaseNote]
    public let build: Int
    public private(set) var open = false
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
        return notes.filter { $0.build <= build }
    }

    public func launch() {
        guard current != nil, store.seen != build else { return }
        open = true
    }

    public func show() {
        open = true
    }

    public func dismiss() {
        open = false
        if current != nil { store.markSeen(build) }
    }
}
