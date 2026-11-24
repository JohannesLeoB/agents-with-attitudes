import Design
import SwiftUI

public enum Raster {
    public static var head: CGFloat { CGFloat(Tokens.Size.headerHeight) }

    public static var row: CGFloat { CGFloat(Tokens.Size.rowHeight) }

    public static var line: CGFloat { CGFloat(Tokens.Size.textLine) }

    public static var section: CGFloat { CGFloat(Tokens.Size.sectionHead) }

    public static var contentTop: CGFloat { CGFloat(Tokens.Size.contentTop) }

    public static var mark: CGFloat { CGFloat(Tokens.Size.symbolSize) }

    public static var markEdge: CGFloat { CGFloat(Tokens.Size.markEdge) }

    public static var textEdge: CGFloat { CGFloat(Tokens.Size.textEdge) }

    public static var markGap: CGFloat { textEdge - markEdge - mark }

    public static var listInset: CGFloat { CGFloat(Tokens.Spacing.step8) }

    public static var rowInset: CGFloat { markEdge - listInset }

    /// Where a mark or control sits in a lane corner: half the head around it, so it shares the corner's centre.
    public static var cornerInset: CGFloat { (head - mark) / 2 }

    /// The radius of a shape whose edge stands this far inside a lane or card, so its corners share the lane corner's centre.
    public static func radius(at inset: CGFloat) -> CGFloat { max(0, CGFloat(Tokens.Radius.lane) - inset) }

    public static var gap: CGFloat { CGFloat(Tokens.Size.headGap) }

    public static var lineTop: CGFloat { (row - line) / 2 }

    public static func onFirstLine(_ height: CGFloat) -> CGFloat { contentTop + (row - height) / 2 }

    public static func indent(_ level: Int) -> CGFloat { CGFloat(Tokens.Size.indentStep) * CGFloat(max(0, level)) }
}
