import CoreTransferable
import Foundation
import UniformTypeIdentifiers

struct ItemDragPayload: Codable, Transferable {
    static let marker = "stash-items"

    var kind: String = ItemDragPayload.marker
    var positions: [Int]

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .json)
    }

    var isValid: Bool { kind == Self.marker && !positions.isEmpty }
}
