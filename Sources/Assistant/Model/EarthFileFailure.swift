public enum EarthFileFailure: Error, Equatable, Sendable {
    case outside(String)
    case missing(String)
    case folder(String)
    case unreadable(String)
    case unmatched(String)
    case ambiguous(String, Int)
    case badPattern(String)
    case failed(String)
    case closed(String)
}
