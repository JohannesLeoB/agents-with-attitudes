import Design
import SwiftUI

public struct TextShimmer: View {
    @Environment(\.appearance) private var appearance
    let text: Text
    let ink: InkSet
    @State private var start = Date()

    public init(text: Text, ink: InkSet = .lane) {
        self.text = text
        self.ink = ink
    }

    @Environment(\.controlActiveState) private var activity

    public var body: some View {
        text
            .foregroundStyle(appearance.color(ink.tertiary))
            .overlay {
                if !appearance.still {
                    TimelineView(.animation(minimumInterval: Tokens.Duration.orbFrame, paused: activity == .inactive)) { context in
                        text
                            .foregroundStyle(appearance.color(ink.primary))
                            .mask { band(phase: phase(context.date)) }
                    }
                    .accessibilityHidden(true)
                }
            }
    }

    private func phase(_ now: Date) -> Double {
        now.timeIntervalSince(start).truncatingRemainder(dividingBy: Tokens.Duration.textShimmer) / Tokens.Duration.textShimmer
    }

    private func band(phase: Double) -> some View {
        GeometryReader { geometry in
            let width = geometry.size.width * CGFloat(Tokens.Ratio.textShimmerBand)
            LinearGradient(colors: [.clear, .black, .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: width)
                .offset(x: -width + (geometry.size.width + width) * CGFloat(phase))
        }
    }
}
