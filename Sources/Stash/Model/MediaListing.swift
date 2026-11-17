import Foundation

public struct MediaListing: Sendable, Equatable {
    public var shown: [MediaFile]
    public var folders: [MediaFolderLine]?
    public var kinds: [MediaKind: Int]
    public var total: Int
    public var bytes: Int
    public var cloud: Int

    public init(shown: [MediaFile] = [], folders: [MediaFolderLine]? = nil, kinds: [MediaKind: Int] = [:], total: Int = 0, bytes: Int = 0,
                cloud: Int = 0) {
        self.shown = shown
        self.folders = folders
        self.kinds = kinds
        self.total = total
        self.bytes = bytes
        self.cloud = cloud
    }
}
