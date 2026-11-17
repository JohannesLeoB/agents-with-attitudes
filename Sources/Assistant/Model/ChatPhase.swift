public enum ChatPhase: Equatable, Sendable {
    case ready
    case listening
    case thinking(String?)
    case answering
    case filing
    case failed
}
