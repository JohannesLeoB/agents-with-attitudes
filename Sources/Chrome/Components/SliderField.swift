import Design
import SwiftUI

public struct SliderField: View {
    @Environment(\.appearance) private var appearance
    let label: Text
    let value: Text
    @Binding var amount: Double
    let range: ClosedRange<Double>
    let step: Double
    let enabled: Bool

    public init(label: Text, value: Text, amount: Binding<Double>, range: ClosedRange<Double>, step: Double, enabled: Bool = true) {
        self.label = label
        self.value = value
        self._amount = amount
        self.range = range
        self.step = step
        self.enabled = enabled
    }

    public var body: some View {
        VStack(spacing: CGFloat(Tokens.Spacing.step4)) {
            HStack(spacing: CGFloat(Tokens.Spacing.step12)) {
                label
                    .designText(\.inkSecondary, size: Tokens.TextSize.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                value
                    .designText(\.ink, size: Tokens.TextSize.small)
                    .monospacedDigit()
            }
            GeometryReader { proxy in
                let width = Double(proxy.size.width)
                let knob = Tokens.Spacing.step16
                let x = share * width
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(appearance.color(\.lineStrong))
                        .frame(height: CGFloat(Tokens.Size.sliderTrack))
                    Capsule()
                        .fill(appearance.color(\.ink))
                        .frame(width: CGFloat(x), height: CGFloat(Tokens.Size.sliderTrack))
                    Circle()
                        .fill(appearance.color(\.lane))
                        .frame(width: CGFloat(knob), height: CGFloat(knob))
                        .ring(Circle(), appearance.color(\.lineStrong))
                        .shadowLayers(Circle(), \.knob)
                        .offset(x: CGFloat(x - knob / 2))
                }
                .frame(height: CGFloat(Tokens.Size.controlHeightSmall))
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    set(Double(drag.location.x) / max(1, width))
                })
            }
            .frame(height: CGFloat(Tokens.Size.controlHeightSmall))
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
        .padding(.top, CGFloat(Tokens.Spacing.step8))
        .padding(.bottom, CGFloat(Tokens.Spacing.step4))
        .opacity(enabled ? 1 : Tokens.Opacity.disabled)
        .allowsHitTesting(enabled)
        .accessibilityElement(children: .combine)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: amount = clamp(amount + step)
            case .decrement: amount = clamp(amount - step)
            @unknown default: break
            }
        }
    }

    private var span: Double { range.upperBound - range.lowerBound }

    private var share: Double { span > 0 ? min(1, max(0, (amount - range.lowerBound) / span)) : 0 }

    private func set(_ share: Double) {
        amount = clamp(range.lowerBound + min(1, max(0, share)) * span)
    }

    private func clamp(_ raw: Double) -> Double {
        let snapped = step > 0 ? range.lowerBound + ((raw - range.lowerBound) / step).rounded() * step : raw
        return min(range.upperBound, max(range.lowerBound, snapped))
    }
}
