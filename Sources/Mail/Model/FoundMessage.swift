import Foundation
import Hub

public struct FoundMessage: Identifiable, Sendable {
    public let inlet: Inlet.ID
    public let summary: MessageSummary

    public var id: String { inlet + "/" + summary.id }
}
