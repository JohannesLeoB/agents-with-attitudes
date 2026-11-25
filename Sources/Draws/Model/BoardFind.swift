import Foundation

public struct BoardFind: Identifiable, Hashable, Sendable {
    public let id: String
    public let url: URL
    public let name: String
    public let place: String

    public init(id: String, url: URL, name: String, place: String) {
        self.id = id
        self.url = url
        self.name = name
        self.place = place
    }
}
