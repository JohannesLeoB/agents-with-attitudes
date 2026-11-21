import Foundation

/// A picture found in the media stash, ready to lay onto a moodboard page.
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
