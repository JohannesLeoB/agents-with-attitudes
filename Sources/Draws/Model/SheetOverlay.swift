import Foundation

/// Two drawings of the same room laid on each other like tracing paper: lines only the older one has, lines only the newer
/// one has, and what both share.
public struct SheetOverlay: Equatable, Sendable {
    public var older: URL
    public var newer: URL
    public var olderPage = 0
    public var newerPage = 0
    /// How far the newer drawing lies shifted against the older one, in points of the older page.
    public var shiftX = 0.0
    public var shiftY = 0.0
    public var showsOlder = true
    public var showsNewer = true

    public init(older: URL, newer: URL) {
        self.older = older
        self.newer = newer
    }

    /// The first two files, ordered by name, so dated names and V1/V2 lie in the order they were drawn.
    public static func pair(_ urls: [URL]) -> SheetOverlay? {
        let sorted = urls.prefix(2).sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        guard sorted.count == 2 else { return nil }
        return SheetOverlay(older: sorted[0], newer: sorted[1])
    }

    public mutating func swap() {
        (older, newer) = (newer, older)
        (olderPage, newerPage) = (newerPage, olderPage)
        (showsOlder, showsNewer) = (showsNewer, showsOlder)
        shiftX = -shiftX
        shiftY = -shiftY
    }
}
