import Foundation

public struct CartLine {
    public let title: String
    public let meta: String
    public let open: @MainActor () -> Void

    public init(title: String, meta: String, open: @escaping @MainActor () -> Void) {
        self.title = title
        self.meta = meta
        self.open = open
    }
}
