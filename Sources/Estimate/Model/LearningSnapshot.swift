import Foundation

struct LearningSnapshot: Sendable, Equatable {
    let sessions: Int
    let adjustments: Int
    let outliers: Int
    let activeFactors: [EstimateFactor]
    let candidates: [EstimateFactor]

    init(sessions: Int, adjustments: Int, outliers: Int, activeFactors: [EstimateFactor], candidates: [EstimateFactor]) {
        self.sessions = sessions
        self.adjustments = adjustments
        self.outliers = outliers
        self.activeFactors = activeFactors
        self.candidates = candidates
    }

    var isEmpty: Bool { activeFactors.isEmpty && candidates.isEmpty }
}
