import Design
import SwiftUI

public struct AlertDot: View {
    @Environment(\.appearance) private var appearance
    let tone: KeyPath<Colors, ColorValue>
    let backdrop: KeyPath<Colors, ColorValue>?

    public init(tone: KeyPath<Colors, ColorValue> = \.signal, backdrop: KeyPath<Colors, ColorValue>? = nil) {
        self.tone = tone
        self.backdrop = backdrop
    }

    public var body: some View {
        let side = CGFloat(Tokens.Spacing.statusDot)
        let line = CGFloat(Tokens.Size.hairline)
        Circle()
            .fill(appearance.color(tone))
            .frame(width: side, height: side)
            .background {
                if let backdrop {
                    Circle().fill(appearance.color(backdrop)).padding(-CGFloat(Tokens.Size.markSeparatorRing))
                }
            }
            .offset(x: line, y: -line)
            .allowsHitTesting(false)
    }
}
