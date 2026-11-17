import Foundation
import Observation

@MainActor
@Observable
public final class FolderConnectorState {
    public private(set) var saved: FolderScheme
    public var draft: FolderScheme
    public private(set) var root: URL?
    public private(set) var unreachable = false
    @ObservationIgnored private let store: FolderConnectorStore
    @ObservationIgnored private var access: ProjectRootAccess?
    @ObservationIgnored public var changed: () -> Void = {}

    public init(store: FolderConnectorStore) {
        self.store = store
        let scheme = store.scheme()
        saved = scheme
        draft = scheme
        if let bookmark = store.bookmark() { attach(bookmark) }
    }

    isolated deinit {
        access?.stop()
    }

    public var connected: Bool { root != nil }

    public var dirty: Bool { draft != saved }

    public var lines: [SchemeLine] { FolderSchemeEngine.lines(draft.folders) }

    public var paths: [String] { FolderSchemeEngine.paths(draft.folders) }

    public var dangling: [ProjectRole] { FolderSchemeEngine.dangling(draft) }

    public var port: FolderProjectAdapter? {
        root.map { FolderProjectAdapter(root: $0, scheme: saved) }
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
    }

    @discardableResult
    public func forget() -> Bool {
        guard (try? store.forget()) != nil else { return false }
        access?.stop()
        access = nil
        root = nil
        unreachable = false
        changed()
        return true
    }

    @discardableResult
    public func save() -> Bool {
        guard (try? store.save(draft)) != nil else { return false }
        saved = draft
        changed()
        return true
    }

    public func reset() {
        draft = .empty
    }

    public func discard() {
        draft = saved
    }

    public func adopt(_ folder: URL) async {
        draft.folders = await Task.detached { FolderProjectAdapter.folders(below: folder) }.value
    }

    public func add(under parent: String?, name: String) {
        draft.folders = FolderSchemeEngine.adding(SchemeFolder(name: name), under: parent, to: draft.folders)
    }

    public func rename(_ id: String, to name: String) {
        guard let old = FolderSchemeEngine.path(of: id, in: draft.folders) else { return }
        draft.folders = FolderSchemeEngine.renaming(id, to: name, in: draft.folders)
        guard let new = FolderSchemeEngine.path(of: id, in: draft.folders), new != old else { return }
        draft.roles = FolderSchemeEngine.following(draft.roles, from: old, to: new)
    }

    public func remove(_ id: String) {
        draft.folders = FolderSchemeEngine.removing(id, from: draft.folders)
    }

    public func indent(_ id: String) {
        move(id) { FolderSchemeEngine.indenting(id, in: $0) }
    }

    public func outdent(_ id: String) {
        move(id) { FolderSchemeEngine.outdenting(id, in: $0) }
    }

    public func assign(_ role: ProjectRole, to path: String?) {
        draft.roles[role.rawValue] = path
    }

    public func path(for role: ProjectRole) -> String? {
        draft.path(for: role)
    }

    private func move(_ id: String, _ change: ([SchemeFolder]) -> [SchemeFolder]) {
        let old = FolderSchemeEngine.path(of: id, in: draft.folders)
        draft.folders = change(draft.folders)
        guard let old, let new = FolderSchemeEngine.path(of: id, in: draft.folders), new != old else { return }
        draft.roles = FolderSchemeEngine.following(draft.roles, from: old, to: new)
    }

    private func attach(_ bookmark: Data) {
        access?.stop()
        access = store.open(bookmark)
        root = access?.url
        unreachable = access == nil
    }
}
