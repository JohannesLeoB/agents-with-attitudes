import Foundation

public struct DatasetSignal: Codable, Equatable, Sendable {
    public var review: Int
    public var failure: String?

    public init(review: Int = 0, failure: String? = nil) {
        self.review = review
        self.failure = failure
    }

    public var alert: Bool { review > 0 || failure != nil }

    public var phrases: [Phrase] {
        var parts: [Phrase] = []
        if let failure { parts.append(Phrase(failure)) }
        if review > 0 { parts.append(Phrase("stash.signal.review", String(review))) }
        return parts
    }
}
