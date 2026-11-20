import Foundation

public enum StockSteps {
    public static let deltas = [-10, -1, 1, 10]

    public static let range: ClosedRange<Int> = 0...Int.max

    public static let lineRange: ClosedRange<Int> = 1...Int.max

    public static func signed(_ delta: Int) -> String { delta > 0 ? "+" + String(delta) : String(delta) }

    public static func key(_ characters: String) -> Int? {
        switch characters {
        case "+": 1
        case "-", "\u{2212}": -1
        default: nil
        }
    }
}
