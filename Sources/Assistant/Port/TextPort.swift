import Foundation

public protocol TextPort: Sendable {
    func text(_ key: String, _ arguments: [String]) -> String
    func count(_ key: String, _ number: Int, _ arguments: [String]) -> String
}
