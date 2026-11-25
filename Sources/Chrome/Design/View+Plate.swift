import Design
import SwiftUI

private struct Plate: ViewModifier {
    @Environment(\.appearance) private var appearance
    let fill: KeyPath<Colors, ColorValue>
    let shown: Bool

    func body(content: Content) -> some View {
        content.background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(shown ? appearance.color(fill) : Color.clear))
    }
}

extension View {
    public func plate(_ fill: KeyPath<Colors, ColorValue>, shown: Bool = true) -> some View {
        modifier(Plate(fill: fill, shown: shown))
    }
}
