import AppKit
import Chrome
import Design
import Stash
import SwiftUI

struct StockRangeSlider: View {
    @Environment(\.appearance) private var appearance
    let quantity: Int
    let unit: String
    @Binding var minimum: Int
    @Binding var target: Int
    let onCommit: () -> Void

    @State private var live: StockRange?
    @State private var active: StockRange.Handle?

    private var range: StockRange { live ?? StockRange(minimum: minimum, target: target) }
    private var scale: Int { RangeTrack.scale(minimum: range.minimum, target: range.target, quantity: quantity) }
    private var handle: CGFloat { CGFloat(Tokens.Size.rangeKnob) }
    private var height: CGFloat { CGFloat(Tokens.Size.rangeHeight) }
    private var bar: CGFloat { CGFloat(Tokens.Spacing.step6) }
    private static let space = "stockrange"

    private func amount(_ value: Int) -> String { StashText.join([String(value), unit], separator: " ") }

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            GeometryReader { proxy in
                let width = max(proxy.size.width - handle, 1)
                let track = RangeTrack(width: width, maximum: scale, step: RangeTrack.step(for: scale))
                let minX = track.position(of: range.minimum) + handle / 2
                let targetX = track.position(of: range.target) + handle / 2
                let quantityX = track.position(of: quantity) + handle / 2
                ZStack(alignment: .leading) {
                    Capsule().fill(appearance.color(\.lineStrong)).frame(height: bar)
                    if range.minimum > 0 {
                        Capsule().fill(appearance.color(\.signal).opacity(Tokens.Opacity.rangeFloor)).frame(width: minX, height: bar)
                    }
                    if range.target > range.minimum {
                        Capsule().fill(appearance.color(\.ink).opacity(Tokens.Opacity.rangeBand))
                            .frame(width: max(targetX - minX, 0), height: bar)
                            .offset(x: minX)
                    }
                    Rectangle().fill(appearance.color(quantity < range.minimum ? \.signal : \.inkSecondary))
                        .frame(width: 2, height: CGFloat(Tokens.Spacing.step16))
                        .offset(x: quantityX - 1)
                        .help(Text(verbatim: appearance.format("stash.range.quantity", amount(quantity))))
                    knob(.minimum, x: minX, track: track, tint: appearance.color(\.signal))
                    if range.target > 0 || active == .target {
                        knob(.target, x: targetX, track: track, tint: appearance.color(\.ink))
                    } else {
                        targetKnob(track: track)
                    }
                }
                .frame(height: height)
                .coordinateSpace(name: Self.space)
            }
            .frame(height: height)
            HStack {
                Text(verbatim: range.minimum == 0 ? appearance.string("stash.range.noMinimum") : appearance.format("stash.range.warn", amount(range.minimum)))
                Spacer(minLength: CGFloat(Tokens.Spacing.step8))
                Text(verbatim: range.target == 0 ? appearance.string("stash.range.noTarget") : appearance.format("stash.range.fill", amount(range.target)))
            }
            .designText(\.inkTertiary, size: Tokens.TextSize.small)
            .monospacedDigit()
        }
    }

    private func drag(_ which: StockRange.Handle, track: RangeTrack) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .onChanged { value in
                active = which
                let base = live ?? StockRange(minimum: minimum, target: target)
                live = base.moving(which, to: track.value(at: value.location.x - handle / 2))
            }
            .onEnded { _ in
                if let live {
                    minimum = live.minimum
                    target = live.target
                }
                live = nil
                active = nil
                onCommit()
            }
    }

    private func knob(_ which: StockRange.Handle, x: CGFloat, track: RangeTrack, tint: Color) -> some View {
        let lifted = active == which
        return Circle()
            .fill(appearance.color(\.sheet))
            .overlay(Circle().strokeBorder(tint, lineWidth: 2))
            .shadow(color: appearance.color(\.dragImageShadow), radius: lifted ? CGFloat(Tokens.Size.knobShadowActive) : 2,
                    y: lifted ? CGFloat(Tokens.Size.knobShadowOffset) : 1)
            .frame(width: handle, height: handle)
            .scaleEffect(lifted ? CGFloat(Tokens.Scale.knobActive) : 1)
            .position(x: x, y: height / 2)
            .animation(.spring(Tokens.Spring.knob), value: active)
            .gesture(drag(which, track: track))
            .accessibilityLabel(appearance.text(which == .minimum ? "stash.range.minimum" : "stash.range.target"))
            .accessibilityValue(Text(verbatim: amount(which == .minimum ? range.minimum : range.target)))
            .accessibilityAdjustableAction { direction in
                let current = which == .minimum ? minimum : target
                let next = direction == .increment ? current + 1 : max(0, current - 1)
                let result = StockRange(minimum: minimum, target: target).moving(which, to: next)
                minimum = result.minimum
                target = result.target
                onCommit()
            }
    }

    private func targetKnob(track: RangeTrack) -> some View {
        let dash = CGFloat(Tokens.Size.dashStep)
        return Circle()
            .strokeBorder(appearance.color(\.inkTertiary).opacity(Tokens.Opacity.targetKnob),
                          style: StrokeStyle(lineWidth: CGFloat(Tokens.Size.dashLine), dash: [dash, dash]))
            .frame(width: handle, height: handle)
            .position(x: track.width + handle / 2, y: height / 2)
            .gesture(drag(.target, track: track))
            .help(appearance.text("stash.range.targetHelp"))
    }
}
