import Foundation
import Observation

@MainActor
@Observable
public final class FolderConnectorState {
    public var scheme: FolderScheme
    public private(set) var root: URL?
    public private(set) var unreachable = false
    public private(set) var unreadable = false
    @ObservationIgnored private let store: FolderConnectorStore
    @ObservationIgnored public var changed: () -> Void = {}

    public init(store: FolderConnectorStore) {
        self.store = store
        do { scheme = try store.scheme() } catch {
            scheme = .empty
            unreadable = true
        }
        if let bookmark = store.bookmark() { attach(bookmark) }
    }

    public var connected: Bool { root != nil }

    public var lines: [SchemeLine] { FolderSchemeEngine.lines(scheme.folders) }

    public var paths: [String] { FolderSchemeEngine.paths(scheme.folders) }

    public var dangling: [ProjectRole] { FolderSchemeEngine.dangling(scheme) }

    public var port: FolderProjectAdapter? {
        unreadable ? nil : root.map { FolderProjectAdapter(root: $0, scheme: scheme) }
    }

    @discardableResult
    public func choose(_ url: URL) -> Bool {
        guard let bookmark = try? store.choose(url) else { return false }
        attach(bookmark)
        changed()
        return root != nil
    }

    public func reconnect() {
        guard root == nil, let bookmark = store.bookmark() else { return }
        attach(bookmark)
        if root != nil { changed() }
    }

    @discardableResult
    public func recheck() -> Bool {
        guard let bookmark = store.bookmark() else { return false }
        let before = root
        attach(bookmark)
        if root != nil, root != before { changed() }
        return root != nil
    }

    @discardableResult
    public func forget() -> Bool {
        guard (try? store.forget()) != nil else { return false }
        root = nil
        unreachable = false
        changed()
        return true
    }

    public func save() throws {
        if unreadable { throw CocoaError(.fileReadCorruptFile) }
        do {
            try store.save(scheme)
        } catch {
            if let stored = try? store.scheme() { scheme = stored }
            throw error
        }
        changed()
    }

    public func clear() throws {
        try store.save(.empty)
        scheme = .empty
        unreadable = false
        changed()
    }

    public func restore(_ previous: FolderScheme) throws {
        try change { $0 = previous }
    }

    public func adopt(_ folder: URL) async throws(SchemeAdoptFailure) {
        let folders: [SchemeFolder]
        do {
            folders = try await Task.detached { try FolderProjectAdapter.folders(below: folder) }.value
        } catch {
            throw .unreadable(String(describing: error))
        }
        do {
            try change { $0.folders = folders }
        } catch {
            throw .unsaved(String(describing: error))
        }
    }

    public func add(under parent: String?, name: String) throws {
        try change { $0.folders = FolderSchemeEngine.adding(SchemeFolder(name: name), under: parent, to: $0.folders) }
    }

    public func rename(_ id: String, to name: String) throws {
        guard let old = FolderSchemeEngine.path(of: id, in: scheme.folders) else { return }
        try change { next in
            next.folders = FolderSchemeEngine.renaming(id, to: name, in: next.folders)
            if let new = FolderSchemeEngine.path(of: id, in: next.folders), new != old {
                next.roles = FolderSchemeEngine.following(next.roles, from: old, to: new)
            }
        }
    }

    public func remove(_ id: String) throws {
        try change { $0.folders = FolderSchemeEngine.removing(id, from: $0.folders) }
    }

    public func indent(_ id: String) throws {
        try move(id) { FolderSchemeEngine.indenting(id, in: $0) }
    }

    public func outdent(_ id: String) throws {
        try move(id) { FolderSchemeEngine.outdenting(id, in: $0) }
    }

    public func assign(_ role: ProjectRole, to path: String?) throws {
        try change { $0.roles[role.rawValue] = path }
    }

    public func path(for role: ProjectRole) -> String? {
        scheme.path(for: role)
    }

    private func move(_ id: String, _ reorder: ([SchemeFolder]) -> [SchemeFolder]) throws {
        let old = FolderSchemeEngine.path(of: id, in: scheme.folders)
        try change { next in
            next.folders = reorder(next.folders)
            if let old, let new = FolderSchemeEngine.path(of: id, in: next.folders), new != old {
                next.roles = FolderSchemeEngine.following(next.roles, from: old, to: new)
            }
        }
    }

    private func change(_ edit: (inout FolderScheme) -> Void) throws {
        if unreadable { throw CocoaError(.fileReadCorruptFile) }
        var next = scheme
        edit(&next)
        guard next != scheme else { return }
        try store.save(next)
        scheme = next
        changed()
    }

    private func attach(_ bookmark: Data) {
        root = store.open(bookmark)
        unreachable = root == nil
    }
}
