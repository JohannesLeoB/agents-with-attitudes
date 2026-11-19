import Foundation

public enum StockFileKind: Sendable, Equatable {
    case proposal
    case list

    var folderName: String { self == .proposal ? "Vorschlaege" : "Listen" }
}

public protocol StockFilePort: Sendable {
    func save(_ content: String, name: String, kind: StockFileKind) throws -> URL
}
