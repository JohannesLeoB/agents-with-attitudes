import Foundation

protocol DiagnosticsPort: Sendable {
    func record(_ kind: DiagnosticEvent.Kind, _ id: String, code: String?)
}

extension DiagnosticsPort {
    func record(_ kind: DiagnosticEvent.Kind, _ id: String) {
        record(kind, id, code: nil)
    }
}
