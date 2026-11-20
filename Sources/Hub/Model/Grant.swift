import Core
import Foundation

public struct Grant: Sendable {
    public let values: [String: String]

    public init(values: [String: String]) {
        self.values = values
    }
}

public struct GrantRenewal: Sendable {
    let onRenewed: @Sendable (Grant) -> Void
    let onFailed: @Sendable (any Error) -> Void

    public init(renewed: @escaping @Sendable (Grant) -> Void, failed: @escaping @Sendable (any Error) -> Void) {
        onRenewed = renewed
        onFailed = failed
    }

    public static let ignoring = GrantRenewal(renewed: { _ in }, failed: { _ in })

    public func renewed(_ grant: Grant) { onRenewed(grant) }

    public func failed(_ error: any Error) { onFailed(error) }
}
