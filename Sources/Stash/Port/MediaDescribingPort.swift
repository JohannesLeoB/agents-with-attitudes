import Foundation

public protocol MediaDescribingPort: Sendable {
    var pack: String { get }
    func describe(_ file: URL, kind: MediaKind) async throws -> MediaFields
}
