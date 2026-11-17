import Foundation

public struct MediaQuery: Equatable, Sendable {
    public var text: String
    public var kinds: Set<MediaKind>
    public var folder: String?
    public var sort: MediaSort

    public init(text: String = "", kinds: Set<MediaKind> = [], folder: String? = nil, sort: MediaSort = .name) {
        self.text = text
        self.kinds = kinds
        self.folder = folder
        self.sort = sort
    }
}
