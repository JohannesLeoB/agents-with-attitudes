import Assistant
import Foundation

public struct TimeProject: Hashable, Sendable, Identifiable {
    public let id: Int
    let customerID: Int
    let name: String
    let isActive: Bool

    init(id: Int, customerID: Int, name: String, isActive: Bool = true) {
        self.id = id
        self.customerID = customerID
        self.name = name
        self.isActive = isActive
    }
}
