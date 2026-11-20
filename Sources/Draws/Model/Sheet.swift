import CoreGraphics
import Foundation

public typealias TextAnchor = Anchor

public enum SheetItem: Sendable {
    case line(CGPoint, CGPoint, width: Double, color: String)
    case rect(CGRect, fill: String?, stroke: String?, width: Double)
    case polygon([CGPoint], fill: String?, stroke: String?, width: Double)
    case text(String, at: CGPoint, size: Double, anchor: TextAnchor, weight: Int, color: String, rotation: Double)
    case raw(DrawingItem)

    var item: DrawingItem {
        switch self {
        case let .raw(item): return item
        case let .line(a, b, width, color): return .line(a, b, Paint(stroke: color, width: width))
        case let .rect(r, fill, stroke, width): return .rect(r, Paint(fill: fill, stroke: stroke, width: width))
        case let .polygon(points, fill, stroke, width): return .polygon(points, Paint(fill: fill, stroke: stroke, width: width))
        case let .text(text, at, size, anchor, weight, color, rotation):
            return .text(Run(text, origin: at, size: size, weight: weight, color: color, anchor: anchor, rotation: rotation))
        }
    }
}

public struct Pick: Sendable, Equatable {
    public var id: String
    public var polygon: [CGPoint]
    public init(id: String, polygon: [CGPoint]) { self.id = id; self.polygon = polygon }

    public func contains(_ p: CGPoint) -> Bool {
        var odd = false
        var j = polygon.count - 1
        for i in polygon.indices {
            let a = polygon[i], b = polygon[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { odd.toggle() }
            j = i
        }
        return odd
    }
}

public struct Sheet: Sendable {
    public var width: Double
    public var height: Double
    public var fonts: SheetFonts
    public var paper: String
    public var items: [SheetItem] = []
    public var defects: [String] = []
    public var cells: [Placed] = []
    public var picks: [Pick] = []

    public func pick(at p: CGPoint) -> String? { picks.last { $0.contains(p) }?.id }

    public var page: Page {
        Page(size: CGSize(width: width, height: height), background: paper, items: items.map(\.item))
    }

    public var faces: [FontFace] {
        [FontFace(role: .sans, family: fonts.sans), FontFace(role: .mono, family: fonts.mono)]
    }
}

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

public struct Placed: Sendable, Equatable {
    public var id: String
    public var scale: Double
    public var fits: Bool
}

public struct Request: Sendable {
    static let isoTitle = "iso"
    static let perspectiveTitle = "perspective"

    public var parts: [Part]
    public var ci: CIPack
    public var template: TemplatePack
    public var project: [String: String]
    public var iso: ViewSpec
    public var dimensions: Bool
    public var style: IsoStyle?
    public var fonts: SheetFonts
    var titleKey = Request.isoTitle
    var scale: Double?
    var widthRoles: Set<String>?
    var heightRoles: Set<String>?
    var joint = 0.0
    var loose: Set<String>?

    public init(parts: [Part], ci: CIPack, template: TemplatePack, project: [String: String],
                iso: ViewSpec = ViewSpec(kind: .iso), dimensions: Bool = true, style: IsoStyle? = nil, fonts: SheetFonts) {
        self.parts = parts; self.ci = ci; self.template = template; self.project = project
        self.iso = iso; self.dimensions = dimensions; self.style = style; self.fonts = fonts
    }
}
