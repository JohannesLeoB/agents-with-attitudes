import Foundation

public struct SheetColumn: Sendable {
    public let title: String
    public let right: Bool
    public let flexible: Bool

    public init(_ title: String, right: Bool = false, flexible: Bool = false) {
        self.title = title
        self.right = right
        self.flexible = flexible
    }
}
