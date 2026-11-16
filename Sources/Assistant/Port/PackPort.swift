import Foundation

public protocol PackPort: Sendable {
    func knowledge() async -> ActiveKnowledge?
    func handout(pack: String?, vehicle: String?) async -> HandoutOutcome
}
