import Foundation
import SwiftData

public final class DiagnosticsRelay: @unchecked Sendable {
    public static let shared = DiagnosticsRelay()

    private struct Route {
        weak var context: ModelContext?
        let port: any DiagnosticsPort
        let failed: @Sendable (any Error) -> Void
    }

    private let lock = NSLock()
    private var routes: [ObjectIdentifier: Route] = [:]

    public func register(_ context: ModelContext, port: any DiagnosticsPort, onSaveFailure failed: @escaping @Sendable (any Error) -> Void) {
        lock.withLock {
            routes = routes.filter { $0.value.context != nil }
            routes[ObjectIdentifier(context)] = Route(context: context, port: port, failed: failed)
        }
    }

    public func unregister(_ context: ModelContext) {
        _ = lock.withLock { routes.removeValue(forKey: ObjectIdentifier(context)) }
    }

    func saveFailed(_ error: any Error, id: String, in context: ModelContext) {
        guard let route = route(for: context) else { return }
        route.port.record(.error, id, code: Self.code(for: error))
        route.failed(error)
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
            DiagnosticsRelay.shared.saveFailed(error, id: id, in: self)
            return false
        }
    }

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
