import Foundation

public struct Contact: Identifiable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var customerNumber: String?

    public init(id: String, name: String, customerNumber: String? = nil) {
        self.id = id
        self.name = name
        self.customerNumber = customerNumber
    }
}
