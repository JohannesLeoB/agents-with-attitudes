import Design
import SwiftUI

public enum Deck {
    public static var row: CGFloat { CGFloat(Tokens.Spacing.step44) }

    public static var inset: CGFloat { CGFloat(Tokens.Radius.card - Tokens.Size.symbolSize / 2) }

    public static var toggleRoom: CGFloat { CGFloat(Tokens.Spacing.step28 + Tokens.Spacing.step20) }

    public static func height(_ rows: Int) -> CGFloat { row + row * CGFloat(rows) }

    public static func bottomRounded(_ radius: Double) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: CGFloat(radius), bottomTrailingRadius: CGFloat(radius),
                               topTrailingRadius: 0)
    }
}
