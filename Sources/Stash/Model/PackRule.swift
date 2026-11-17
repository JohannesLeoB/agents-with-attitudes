import Foundation

public enum PackTerm: Hashable, Sendable {
    case field(String)
    case text(String)
    case number(Double)
}

public enum PackComparison: String, Hashable, Sendable, CaseIterable {
    case equal = "=="
    case unequal = "!="
    case less = "<"
    case lessOrEqual = "<="
    case greater = ">"
    case greaterOrEqual = ">="
}

public indirect enum PackRule: Hashable, Sendable {
    case compare(PackTerm, PackComparison, PackTerm)
    case begins(PackTerm, PackTerm)
    case contains(PackTerm, PackTerm)
    case notIn(PackTerm, [PackTerm])
    case and(PackRule, PackRule)
    case or(PackRule, PackRule)
}
