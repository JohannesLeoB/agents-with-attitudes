import Foundation

enum AirtableFailure: Error, Equatable, Sendable {
    case notConnected
    case invalidResponse
    case http(Int)
    case rejected(Int, String)
    case decoding
    case unmapped(Int)

    var detail: String {
        switch self {
        case .notConnected: "notConnected"
        case .invalidResponse: "invalidResponse"
        case .http(let code): "http \(code)"
        case .rejected(let code, let message): "http \(code): \(message)"
        case .decoding: "decoding"
        case .unmapped(let count): "unmapped \(count)"
        }
    }
}
