import Foundation

public struct DeskSnapshot: Sendable, Codable, Equatable {
    public var currentID: String
    public var lanes: [String: LaneMode]
    public var blob: BlobPlacement
    public var face: AssistantFace?
}
