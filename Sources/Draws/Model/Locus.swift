import Foundation

public struct Locus: Hashable, Sendable {
    public var run: Int
    public var item: Int
    public init(run: Int, item: Int) { self.run = run; self.item = item }

    public func id(prefix: String) -> String { "\(prefix)r\(run)c\(item)" }
}
