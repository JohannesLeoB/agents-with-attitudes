import CoreGraphics
import Foundation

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
