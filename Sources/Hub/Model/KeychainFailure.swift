import Core
import Foundation

enum KeychainFailure: Error, Equatable, Sendable {
    case status(Int32)
}
