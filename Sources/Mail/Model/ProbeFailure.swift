import Foundation
import Hub

struct ProbeFailure: Error, Equatable, Sendable {
    let step: ProbeStep
    let reason: MailFailure
}
