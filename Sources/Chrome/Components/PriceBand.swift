import Design
import SwiftUI

public struct PriceBand: View {
    @Environment(\.appearance) private var appearance
    let from: Text
    let note: Text
    let to: Text
    let start: Double
    let share: Double

    public init(from: Text, note: Text, to: Text, start: Double, share: Double) {
        self.from = from
        self.note = note
        self.to = to
        self.start = start
        self.share = share
    }

    public var body: some View {
        VStack(spacing: CGFloat(Tokens.Spacing.step4 + Tokens.Spacing.step2)) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(appearance.color(\.well))
                    Capsule()
                        .fill(appearance.mood(\.apricot))
                        .frame(width: proxy.size.width * CGFloat(share))
                        .offset(x: proxy.size.width * CGFloat(start))
                }
            }
            .frame(height: CGFloat(Tokens.Size.priceBandHeight))
            .animation(appearance.ease(Tokens.Duration.toggle), value: start)
            .animation(appearance.ease(Tokens.Duration.toggle), value: share)
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                from.designText(\.ink, size: Tokens.TextSize.small)
                Spacer(minLength: 0)
                note.designText(\.inkTertiary, size: Tokens.TextSize.small)
                Spacer(minLength: 0)
                to.designText(\.ink, size: Tokens.TextSize.small)
            }
            .monospacedDigit()
            .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}
