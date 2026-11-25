import Foundation

/// A net price range for the drawn kitchen, from the company's estimator; it is a guess and says so.
public struct PriceGuess: Sendable, Equatable {
    public let low: Double
    public let high: Double
    public let likely: Double
    public let confidence: Double

    public init(low: Double, high: Double, likely: Double, confidence: Double) {
        self.low = low
        self.high = high
        self.likely = likely
        self.confidence = confidence
    }
}
