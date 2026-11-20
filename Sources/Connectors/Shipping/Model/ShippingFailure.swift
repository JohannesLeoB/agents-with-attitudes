import Foundation

public enum ShippingFailure: Error, Equatable, Sendable {
    case noKey
    case unsupported
    case http(Int)
    case transport(String)
    case parse(String)

    var detail: String {
        switch self {
        case .noKey: "noKey"
        case .unsupported: "unsupported"
        case .http(let code): "http \(code)"
        case .transport(let reason): "transport \(reason)"
        case .parse(let reason): "parse \(reason)"
        }
    }
}
