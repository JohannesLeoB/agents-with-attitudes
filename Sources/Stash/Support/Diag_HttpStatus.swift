import Foundation

struct HttpStatus: Error, Equatable, Sendable {
    let code: Int

    init(code: Int) {
        self.code = code
    }

    var kind: FailureKindHint {
        switch code {
        case 401, 403: .signIn
        case 408, 425, 429, 500...599: .transient
        default: .rejected
        }
    }

    static func of(_ error: any Error) -> HttpStatus? {
        if let status = error as? HttpStatus { return status }
        if let carrier = error as? any StatusErrorPort { return HttpStatus(code: carrier.status) }
        return nil
    }

    static func isShape(_ error: any Error) -> Bool {
        error is any ShapeErrorPort
    }
}

enum FailureKindHint: Sendable {
    case transient
    case signIn
    case rejected
}

protocol ShapeErrorPort: Error {}

protocol StatusErrorPort: Error {
    var status: Int { get }
}
