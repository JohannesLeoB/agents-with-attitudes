import CoreGraphics
import Foundation

public struct FrontLeaf: Hashable, Sendable {
    public let id: String
    public let frame: CGRect
    public let type: FrontType
    public let hinge: HingeSide?
    public let width: Double
    public let height: Double
}
