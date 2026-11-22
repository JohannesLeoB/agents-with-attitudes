import Foundation

struct ProbeFailure: Error, Equatable, Sendable {
    let step: ProbeStep
    let reason: MailFailure
}
