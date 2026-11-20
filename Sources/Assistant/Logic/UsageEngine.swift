import Core
import Foundation
import Storage
import os

public enum UsageEngine {
    static let million = 1_000_000.0
    static let secondsPerDay = 86_400.0
    static let cacheReadShare = 0.1
    static let cacheWriteShare = 1.25

    static func price(_ text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(cleaned), value > 0 else { return nil }
        return value
    }

    public static func estimate(_ totals: UsageTotals, input: String, output: String) -> Double? {
        guard let inputPrice = price(input), let outputPrice = price(output) else { return nil }
        let fresh = Double(totals.input - totals.cacheRead - totals.cacheWrite)
        let weighted = fresh + Double(totals.cacheRead) * cacheReadShare + Double(totals.cacheWrite) * cacheWriteShare
        let cost = weighted / million * inputPrice + Double(totals.output) / million * outputPrice
        return (cost * 2).rounded() / 2
    }

    public static func days(since: Date, now: Date) -> Int {
        max(0, Int((now.timeIntervalSince(since) / secondsPerDay).rounded(.down)))
    }

    public static func scaled(_ tokens: Int) -> (amount: Double, millions: Bool) {
        let value = Double(tokens)
        return value >= million ? (value / million, true) : ((value / 1000).rounded(), false)
    }
}
