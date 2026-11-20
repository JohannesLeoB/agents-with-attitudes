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
        root.map { FolderProjectAdapter(root: $0, scheme: scheme) }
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
    public func recheck() -> Bool {
        guard let bookmark = store.bookmark() else { return false }
        attach(bookmark)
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

    @discardableResult
    public func save() -> Bool {
        guard !unreadable, (try? store.save(scheme)) != nil else { return false }
        changed()
        return true
    }

    @discardableResult
    public func clear() -> Bool {
        scheme = .empty
        unreadable = false
        return save()
    }

    @discardableResult
    public func adopt(_ folder: URL) async -> Bool {
        scheme.folders = await Task.detached { FolderProjectAdapter.folders(below: folder) }.value
        return save()
    }

    @discardableResult
    public func add(under parent: String?, name: String) -> Bool {
        scheme.folders = FolderSchemeEngine.adding(SchemeFolder(name: name), under: parent, to: scheme.folders)
        return save()
    }

    @discardableResult
    public func rename(_ id: String, to name: String) -> Bool {
        guard let old = FolderSchemeEngine.path(of: id, in: scheme.folders) else { return true }
        scheme.folders = FolderSchemeEngine.renaming(id, to: name, in: scheme.folders)
        if let new = FolderSchemeEngine.path(of: id, in: scheme.folders), new != old {
            scheme.roles = FolderSchemeEngine.following(scheme.roles, from: old, to: new)
        }
        return save()
    }

    @discardableResult
    public func remove(_ id: String) -> Bool {
        scheme.folders = FolderSchemeEngine.removing(id, from: scheme.folders)
        return save()
    }

    @discardableResult
    public func indent(_ id: String) -> Bool {
        move(id) { FolderSchemeEngine.indenting(id, in: $0) }
    }

    @discardableResult
    public func outdent(_ id: String) -> Bool {
        move(id) { FolderSchemeEngine.outdenting(id, in: $0) }
    }

    @discardableResult
    public func assign(_ role: ProjectRole, to path: String?) -> Bool {
        scheme.roles[role.rawValue] = path
        return save()
    }

    public func path(for role: ProjectRole) -> String? {
        scheme.path(for: role)
    }

    private func move(_ id: String, _ change: ([SchemeFolder]) -> [SchemeFolder]) -> Bool {
        let old = FolderSchemeEngine.path(of: id, in: scheme.folders)
        scheme.folders = change(scheme.folders)
        if let old, let new = FolderSchemeEngine.path(of: id, in: scheme.folders), new != old {
            scheme.roles = FolderSchemeEngine.following(scheme.roles, from: old, to: new)
        }
        return save()
    }

    private func attach(_ bookmark: Data) {
        root = store.open(bookmark)
        unreachable = root == nil
    }
}
