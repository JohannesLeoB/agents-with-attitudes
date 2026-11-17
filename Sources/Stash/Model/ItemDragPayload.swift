import CoreTransferable
import Foundation
import UniformTypeIdentifiers

public struct ItemDragPayload: Codable, Transferable {
    public static let marker = "stash-items"

    public var kind: String = ItemDragPayload.marker
    public var positions: [Int]

    public init(kind: String = ItemDragPayload.marker, positions: [Int]) {
        self.kind = kind
        self.positions = positions
    }

    public static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .json)
    }

    public var isValid: Bool { kind == Self.marker && !positions.isEmpty }
}
