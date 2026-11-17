import Foundation

public enum ProsePiece: Equatable, Sendable {
    case heading(String)
    case paragraph(String)
    case bullets([String])
    case numbered([String])
    case table(header: [String], rows: [[String]])
    case quote(String)
    case code(String)
    case rule
}

public struct ProseText: Equatable, Sendable {
    public let pieces: [ProsePiece]
    public let proposals: [String]

    public init(pieces: [ProsePiece], proposals: [String]) {
        self.pieces = pieces
        self.proposals = proposals
    }
}
