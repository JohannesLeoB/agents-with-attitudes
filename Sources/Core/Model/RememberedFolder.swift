import Foundation

public struct RememberedFolder: Sendable, Equatable {
    public let url: URL
    public let renewed: Data?

    public init(url: URL, renewed: Data? = nil) {
        self.url = url
        self.renewed = renewed
    }
}
