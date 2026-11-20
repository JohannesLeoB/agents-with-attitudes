import Foundation

public struct CostEstimate: Sendable, Equatable {
    public let estimateID: String
    public let projectID: String
    public let minNet: Double
    public let maxNet: Double
    public let midNet: Double
    public let confidence: Double
    public let evidenceCount: Int
    let costFloor: Double
    let costFloorRatio: Double
    public let modelLabel: EstimateNote?
    public let hints: [EstimateNote]
    public let lines: [EstimateBreakdownLine]
    public let excludes: [EstimateNote]

    public init(
        estimateID: String,
        projectID: String,
        minNet: Double,
        maxNet: Double,
        midNet: Double,
        confidence: Double,
        evidenceCount: Int,
        costFloor: Double,
        costFloorRatio: Double,
        modelLabel: EstimateNote? = nil,
        hints: [EstimateNote] = [],
        lines: [EstimateBreakdownLine] = [],
        excludes: [EstimateNote] = []
    ) {
        self.estimateID = estimateID
        self.projectID = projectID
        self.minNet = minNet
        self.maxNet = maxNet
        self.midNet = midNet
        self.confidence = confidence
        self.evidenceCount = evidenceCount
        self.costFloor = costFloor
        self.costFloorRatio = costFloorRatio
        self.modelLabel = modelLabel
        self.hints = hints
        self.lines = lines
        self.excludes = excludes
    }
}
