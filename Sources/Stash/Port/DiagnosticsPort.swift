import Foundation

public protocol DiagnosticsPort: Sendable {
    func record(_ kind: DiagnosticEvent.Kind, _ id: String, code: String?)
}

extension DiagnosticsPort {
    public func record(_ kind: DiagnosticEvent.Kind, _ id: String) {
        record(kind, id, code: nil)
    }
}
