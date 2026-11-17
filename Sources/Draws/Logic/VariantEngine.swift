import Foundation

public enum VariantEngine {
    public static let folder = "entwuerfe"
    static let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
    static let bandBase = 0.1
    static let bandMinimum = 0.04
    static let bandMaximum = 0.6
    static let bandReference = 2400.0
    static let bandSpread = 6000.0
    static let bandShareBase = 0.18
    static let bandSharePerSegment = 0.03

    public static func path(_ letter: String) -> String {
        folder + "/" + letter + ".json"
    }

    public static func letter(_ path: String) -> String {
        ((path as NSString).lastPathComponent as NSString).deletingPathExtension
    }

    public static func nextLetter(taken: Set<String>) -> String {
        var round = 0
        while true {
            for letter in letters {
                let candidate = round == 0 ? String(letter) : String(letter) + String(round)
                if !taken.contains(candidate) { return candidate }
            }
            round += 1
        }
    }

    public static func sorted(_ variants: [Variant]) -> [Variant] {
        variants.sorted(by: precedes)
    }

    public static func precedes(_ left: Variant, _ right: Variant) -> Bool {
        if left.letter.count != right.letter.count { return left.letter.count < right.letter.count }
        return left.letter < right.letter
    }

    public static func bandStart(total: Int) -> Double {
        min(bandMaximum, max(bandMinimum, bandBase + (Double(total) - bandReference) / bandSpread))
    }

    public static func bandShare(count: Int, start: Double) -> Double {
        min(1 - start, bandShareBase + Double(count) * bandSharePerSegment)
    }
}
