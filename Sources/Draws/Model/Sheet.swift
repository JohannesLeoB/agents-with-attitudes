import CoreGraphics
import Foundation

public typealias TextAnchor = Anchor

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
