import CoreGraphics
import Foundation

public struct Cell: Sendable, Equatable, Identifiable {
    public var id: String
    public var view: ViewKind
    public var frame: CGRect
    public var scale: Double?
    public var dims: Bool

    public init(id: String, view: ViewKind, frame: CGRect, scale: Double? = nil, dims: Bool = true) {
        self.id = id; self.view = view; self.frame = frame; self.scale = scale; self.dims = dims
    }
}
