import Design
import SwiftUI

public enum Deck {
    public static var row: CGFloat { Raster.head }

    /// The deck lies in the lane's bottom corner, so its mark sits concentric with it.
    public static var inset: CGFloat { Raster.cornerInset }

    /// Keeps the deck's names on the text edge of the rows above.
    public static var labelGap: CGFloat { Raster.textEdge - inset - Raster.mark }

    public static var toggleRoom: CGFloat { CGFloat(Tokens.Size.controlHeight + Tokens.Spacing.step20) }

    public static func height(_ rows: Int) -> CGFloat { row + row * CGFloat(rows) }

    public static func bottomRounded(_ radius: Double) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: CGFloat(radius), bottomTrailingRadius: CGFloat(radius),
                               topTrailingRadius: 0)
    }
}
