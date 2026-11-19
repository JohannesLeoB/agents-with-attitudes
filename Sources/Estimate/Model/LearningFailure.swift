import Foundation

enum LearningFailure: Error, Equatable, Sendable {
    case sessionNotFound(String)
    case candidateNotFound(String)
    case candidateNotPromotable(String)
    case recordNotFound(String)
    case cabinetSnapshotMissing(String)
    case cabinetTargetNotInSession(key: String, sessionID: String)
    case unknownCabinetTarget(String)
}
