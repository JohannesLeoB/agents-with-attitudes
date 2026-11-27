import Foundation
import SwiftData

public final class DiagnosticsRelay: @unchecked Sendable {
    public static let shared = DiagnosticsRelay()

    private struct Route {
        weak var context: ModelContext?
        let port: any DiagnosticsPort
        let failed: @Sendable (any Error, String) -> Void
    }

    private let lock = NSLock()
    private var routes: [ObjectIdentifier: Route] = [:]

    public func register(_ context: ModelContext, port: any DiagnosticsPort, onFailure failed: @escaping @Sendable (any Error, String) -> Void) {
        lock.withLock {
            routes = routes.filter { $0.value.context != nil }
            routes[ObjectIdentifier(context)] = Route(context: context, port: port, failed: failed)
        }
    }

    public func unregister(_ context: ModelContext) {
        _ = lock.withLock { routes.removeValue(forKey: ObjectIdentifier(context)) }
    }

    func failed(_ error: any Error, id: String, key: String, in context: ModelContext) {
        guard let route = route(for: context) else { return }
        route.port.record(.error, id, code: Self.code(for: error))
        route.failed(error, key)
    }

    private func route(for context: ModelContext) -> Route? {
        lock.withLock {
            guard let route = routes[ObjectIdentifier(context)], route.context === context else { return nil }
            return route
        }
    }

    public static func code(for error: any Error) -> String {
        let nsError = error as NSError
        let domain = nsError.domain.replacingOccurrences(of: " ", with: "")
        return "\(domain).\(nsError.code)"
    }
}

extension ModelContext {
    @discardableResult
    public func saveLogged(_ id: String = "save") -> Bool {
        do {
            try save()
            return true
        } catch {
            DiagnosticsRelay.shared.failed(error, id: id, key: Self.saveFailedKey, in: self)
            return false
        }
    }

    public func fetchLogged<Model: PersistentModel>(_ descriptor: FetchDescriptor<Model>, _ id: String = "read") -> [Model]? {
        do {
            return try fetch(descriptor)
        } catch {
            DiagnosticsRelay.shared.failed(error, id: id, key: Self.readStoppedKey, in: self)
            return nil
        }
    }

    public func countLogged<Model: PersistentModel>(_ descriptor: FetchDescriptor<Model>, _ id: String = "read") -> Int? {
        do {
            return try fetchCount(descriptor)
        } catch {
            DiagnosticsRelay.shared.failed(error, id: id, key: Self.readStoppedKey, in: self)
            return nil
        }
    }

    public static let saveFailedKey = "stash.save.failed"
    public static let readStoppedKey = "stash.read.stopped"

    public func savePending(_ id: String = "save") -> Bool {
        !hasChanges || saveLogged(id)
    }

    public func change<T>(_ body: () throws -> T) throws -> T {
        if hasChanges { try save() }
        do {
            let result = try body()
            try save()
            return result
        } catch {
            rollback()
            throw error
        }
    }
}
