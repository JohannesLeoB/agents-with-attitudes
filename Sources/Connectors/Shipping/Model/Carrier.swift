import Foundation

enum Carrier: String, Codable, Sendable, CaseIterable, Equatable {
    case dhl
    case hermes
    case unknown
}
