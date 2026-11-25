import Foundation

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
