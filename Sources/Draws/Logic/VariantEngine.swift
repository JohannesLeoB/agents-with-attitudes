import Foundation

public enum VariantEngine {
    public static let folder = "entwuerfe"
    static let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")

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
}
