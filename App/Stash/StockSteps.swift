import Design

enum StockSteps {
    static var deltas: [Int] {
        let small = Tokens.Count.stockStepSmall
        let large = Tokens.Count.stockStepLarge
        return [-large, -small, small, large]
    }

    static var range: ClosedRange<Int> { 0...Tokens.Count.stockMaximum }

    static var lineRange: ClosedRange<Int> { 1...Tokens.Count.lineQuantityMaximum }

    static func signed(_ delta: Int) -> String { delta > 0 ? "+" + String(delta) : String(delta) }

    static func key(_ characters: String) -> Int? {
        switch characters {
        case "+": 1
        case "-", "\u{2212}": -1
        default: nil
        }
    }
}
