import Foundation

public struct DatasetSignal: Codable, Equatable, Sendable {
    public var review: Int
    public var failure: String?

    public init(review: Int = 0, failure: String? = nil) {
        self.review = review
        self.failure = failure
    }

    public var alert: Bool { review > 0 || failure != nil }

    public var hint: String? {
        var parts: [String] = []
        if let failure { parts.append(failure) }
        if review > 0 { parts.append("\(review) zu prüfen") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
