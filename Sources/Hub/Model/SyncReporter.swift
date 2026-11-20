import Foundation

public struct SyncReporter: Sendable {
    private let deliver: @Sendable (RunProgress) -> Void

    public init(_ deliver: @escaping @Sendable (RunProgress) -> Void) {
        self.deliver = deliver
    }

    public func callAsFunction(done: Int, total: Int) {
        guard let progress = RunProgress(done: done, total: total) else { return }
        deliver(progress)
    }
}
