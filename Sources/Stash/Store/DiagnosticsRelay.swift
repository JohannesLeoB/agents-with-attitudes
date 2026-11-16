import Foundation
import SwiftData

final class DiagnosticsRelay: @unchecked Sendable {
    static let shared = DiagnosticsRelay()

    private let lock = NSLock()
    private var target: (any DiagnosticsPort)?
    private var failureHandler: (@Sendable (any Error) -> Void)?

    func attach(_ port: any DiagnosticsPort) {
        lock.withLock { target = port }
    }

    func onSaveFailure(_ handler: @escaping @Sendable (any Error) -> Void) {
        lock.withLock { failureHandler = handler }
    }

    func reportSaveFailure(_ error: any Error) {
        let handler = lock.withLock { failureHandler }
        handler?(error)
    }

    func record(_ kind: DiagnosticEvent.Kind, _ id: String, code: String? = nil) {
        let port = lock.withLock { target }
        port?.record(kind, id, code: code)
    }

    static func code(for error: any Error) -> String {
        if let status = HttpStatus.of(error) { return "http.\(status.code)" }
        let nsError = error as NSError
        let domain = nsError.domain.replacingOccurrences(of: " ", with: "")
        return "\(domain).\(nsError.code)"
    }
}

extension ModelContext {
    @discardableResult
    func saveLogged(_ id: String = "save") -> Bool {
        do {
            try save()
            return true
        } catch {
            DiagnosticsRelay.shared.record(.error, id, code: DiagnosticsRelay.code(for: error))
            DiagnosticsRelay.shared.reportSaveFailure(error)
            return false
        }
    }
}
