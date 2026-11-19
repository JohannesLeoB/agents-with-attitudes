import Design
import Shell
import SwiftUI

public struct DeckFlight: View {
    @Environment(\.appearance) private var appearance
    let entry: DeckEntry
    let level: Int
    let lifted: Bool

    public init(entry: DeckEntry, level: Int, lifted: Bool) {
        self.entry = entry
        self.level = level
        self.lifted = lifted
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.card))
        let ink = appearance.color(\.ink)
        DeckMark(mark: entry.mark, name: entry.name, ink: ink, trailing: Deck.inset)
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity)
            .animation(appearance.ease(Tokens.Duration.switchFade, Tokens.Easing.glassIn)) {
                $0.background(lifted ? appearance.color(\.lane) : appearance.paint(appearance.stackStep(level).surface), in: shape)
            }
            .animation(appearance.ease(Tokens.Duration.switchFade, Tokens.Easing.glassIn)) {
                $0.ring(shape, appearance.color(lifted ? \.line : \.dragImageRing))
                    .background {
                        shape.inset(by: CGFloat(-Tokens.Size.dragImageShadowSpread))
                            .fill(lifted ? appearance.color(\.dragImageShadow) : Color.clear)
                            .blur(radius: CGFloat(Tokens.Size.dragImageShadowBlur / 2))
                            .offset(y: CGFloat(Tokens.Size.dragImageShadowOffset))
                    }
            }
            .animation(appearance.ease(Tokens.Duration.switchLift, Tokens.Easing.glassOut)) {
                $0.offset(y: lifted ? 0 : Deck.height(level))
            }
            .animation(appearance.ease(Tokens.Duration.switchFlightFade, Tokens.Easing.glassIn, delay: Tokens.Duration.switchFade)) {
                $0.opacity(lifted ? 0 : 1)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
