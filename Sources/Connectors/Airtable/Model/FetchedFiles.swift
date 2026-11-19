import Foundation

public struct FetchedFiles: Equatable, Sendable {
    public var found: [String: URL] = [:]
    public var skipped: [String] = []

    public init(found: [String: URL] = [:], skipped: [String] = []) {
        self.found = found
        self.skipped = skipped
    }
}
