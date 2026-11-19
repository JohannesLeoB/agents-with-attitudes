import Foundation
import Hub
import Shell

public enum ListState: Equatable, Sendable {
    case empty(folder: String)
    case emptySearch(query: String, folder: String)
    case loading
    case loadingMore
    case loaded
    case noFilterMatch
    case failed(Hint)
    case notConnected(Connector.ID?)
    case signInExpired(Connector.ID)
    case offline(lastSync: Date?)
}

enum LoadPhase: Equatable {
    case settled
    case loading
    case loadingMore
    case failed(Hint)
    case notConnected
    case offline(Date?)
}

public struct RowWindow: Equatable, Sendable {
    public let items: [RowPresentation]
    public let total: Int
}

public enum ListTail: Equatable, Sendable {
    case older
    case moreResults

    public var key: String {
        switch self {
        case .older: "mail.list.older"
        case .moreResults: "mail.list.moreResults"
        }
    }
}
