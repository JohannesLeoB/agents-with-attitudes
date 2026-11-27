import CoreTransferable
import Foundation

struct TaskDragPayload: Codable, Transferable, Sendable {
    let id: String

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .json)
    }
}
