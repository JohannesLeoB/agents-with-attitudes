import Design

public enum CardStackEngine {
    public static func tops(count: Int) -> [Double] {
        var result: [Double] = []
        var next = Tokens.Size.contentTop + (Tokens.Size.rowHeight - Tokens.Size.headerHeight) / 2
        for index in 0..<count {
            result.append(next)
            next += (count - 1 - index) > Tokens.Count.stackHeads ? Tokens.Spacing.step8 : Tokens.Size.headerHeight
        }
        return result
    }

    public static func levelIndex(depth: Int) -> Int {
        min(depth, Tokens.stackLight.count) - 1
    }

    public static func metaOpacity(depth: Int) -> Double {
        levelIndex(depth: depth) >= Tokens.stackLight.count - 2 ? Tokens.Opacity.cardMetaDeep : Tokens.Opacity.cardMeta
    }
}
