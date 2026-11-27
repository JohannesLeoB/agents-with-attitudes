import Foundation

public struct LinkChoice: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let place: String

    public init(id: String, name: String, place: String) {
        self.id = id
        self.name = name
        self.place = place
    }
}
