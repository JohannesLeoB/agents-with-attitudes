import Core
import Foundation

public enum StockFileKind: Sendable, Equatable {
    case proposal
    case list

    var folderName: String { self == .proposal ? AppFolders.proposals : AppFolders.lists }
}

public protocol StockFilePort: Sendable {
    func save(_ content: String, name: String, kind: StockFileKind) async throws -> URL
}
