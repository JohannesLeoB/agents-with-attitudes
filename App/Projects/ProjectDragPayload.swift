import CoreTransferable
import UniformTypeIdentifiers

struct ProjectDragPayload: Codable, Transferable, Sendable {
    static let marker = "alfa-project"

    var kind = ProjectDragPayload.marker
    let id: String

    init(id: String) {
        self.id = id
    }

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .json)
    }

    var isValid: Bool { kind == Self.marker && !id.isEmpty }
}
