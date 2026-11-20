import CoreGraphics
import Foundation

public enum SheetExporter {
    public static func draw(_ s: Sheet, in ctx: CGContext) {
        Painter.draw(s.page, fonts: s.faces, in: ctx)
    }
}
