import Design
import SwiftUI

public struct RangeSlider: View {
    public enum Handle: Sendable {
        case lower
        case upper
    }

    @Environment(\.appearance) private var appearance
    @Binding var lower: Int
    @Binding var upper: Int
    let marker: Int
    let lowerLabel: Text
    let upperLabel: Text
    let markerHelp: Text
    let upperHelp: Text
    let value: (Int) -> Text
    let move: (Handle, Int, Int, Int) -> (lower: Int, upper: Int)
    let onCommit: () -> Void

    @State private var live: (lower: Int, upper: Int)?
    @State private var active: Handle?
    private static let space = "rangeslider"

    public init(lower: Binding<Int>, upper: Binding<Int>, marker: Int, lowerLabel: Text, upperLabel: Text, markerHelp: Text, upperHelp: Text,
                value: @escaping (Int) -> Text, move: @escaping (Handle, Int, Int, Int) -> (lower: Int, upper: Int), onCommit: @escaping () -> Void) {
        self._lower = lower
        self._upper = upper
        self.marker = marker
        self.lowerLabel = lowerLabel
        self.upperLabel = upperLabel
        self.markerHelp = markerHelp
        self.upperHelp = upperHelp
        self.value = value
        self.move = move
        self.onCommit = onCommit
    }

    private var shown: (lower: Int, upper: Int) { live ?? (lower, upper) }
    private var knob: CGFloat { CGFloat(Tokens.Size.sliderKnob) }
    private var height: CGFloat { CGFloat(Tokens.Size.sliderHeight) }
    private var stroke: CGFloat { CGFloat(Tokens.Size.sliderStroke) }

    public static func scale(_ values: Int...) -> Int {
        let top = Double(values.max() ?? 0) * Tokens.Ratio.sliderHeadroom
        let step = Double(Tokens.Count.sliderScaleStep)
        return max(Int((top / step).rounded(.up) * step), Tokens.Count.sliderScaleMinimum)
    }

    public var body: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width - knob, 1)
            let scale = Self.scale(shown.lower, shown.upper, marker)
            let lowerX = position(shown.lower, scale: scale, width: width)
            let upperX = position(shown.upper, scale: scale, width: width)
            ZStack(alignment: .leading) {
                Capsule().fill(appearance.color(\.lineStrong)).frame(height: CGFloat(Tokens.Spacing.step6))
                if shown.lower > 0 {
                    Capsule().fill(appearance.color(\.signal).opacity(Tokens.Opacity.sliderFloor)).frame(width: lowerX, height: CGFloat(Tokens.Spacing.step6))
                }
                if shown.upper > shown.lower {
                    Capsule().fill(appearance.color(\.ink).opacity(Tokens.Opacity.sliderBand))
                        .frame(width: max(upperX - lowerX, 0), height: CGFloat(Tokens.Spacing.step6))
                        .offset(x: lowerX)
                }
                Rectangle().fill(appearance.color(marker < shown.lower ? \.signal : \.inkSecondary))
                    .frame(width: stroke, height: CGFloat(Tokens.Spacing.step16))
                    .offset(x: position(marker, scale: scale, width: width) - stroke / 2)
                    .help(markerHelp)
                handle(.lower, x: lowerX, scale: scale, width: width, tint: appearance.color(\.signal))
                if shown.upper > 0 || active == .upper {
                    handle(.upper, x: upperX, scale: scale, width: width, tint: appearance.color(\.ink))
                } else {
                    Circle()
                        .strokeBorder(appearance.color(\.inkTertiary).opacity(Tokens.Opacity.sliderUnset),
                                      style: StrokeStyle(lineWidth: CGFloat(Tokens.Size.sliderDashStroke), dash: [CGFloat(Tokens.Size.sliderDashGap)]))
                        .frame(width: knob, height: knob)
                        .position(x: width + knob / 2, y: height / 2)
                        .gesture(drag(.upper, scale: scale, width: width))
                        .help(upperHelp)
                }
            }
            .frame(height: height)
            .coordinateSpace(name: Self.space)
        }
        .frame(height: height)
    }

    private func position(_ value: Int, scale: Int, width: CGFloat) -> CGFloat {
        CGFloat(min(max(value, 0), scale)) / CGFloat(max(scale, 1)) * width + knob / 2
    }

    private func value(at x: CGFloat, scale: Int, width: CGFloat) -> Int {
        let step = scale > Tokens.Count.sliderFineLimit ? Tokens.Count.sliderCoarseStep : 1
        let raw = Double(min(max(x - knob / 2, 0), width) / width) * Double(scale)
        return min(max(Int((raw / Double(step)).rounded()) * step, 0), scale)
    }

    private func drag(_ which: Handle, scale: Int, width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .onChanged { gesture in
                active = which
                let base = live ?? (lower, upper)
                live = move(which, value(at: gesture.location.x, scale: scale, width: width), base.lower, base.upper)
            }
            .onEnded { _ in
                if let live {
                    lower = live.lower
                    upper = live.upper
                }
                live = nil
                active = nil
                onCommit()
            }
    }

    private func handle(_ which: Handle, x: CGFloat, scale: Int, width: CGFloat, tint: Color) -> some View {
        let lifted = active == which
        return Circle()
            .fill(appearance.color(\.sheet))
            .overlay(Circle().strokeBorder(tint, lineWidth: stroke))
            .shadow(color: appearance.color(\.dragImageShadow), radius: CGFloat(lifted ? Tokens.Size.sliderKnobShadow : Tokens.Size.sliderStroke),
                    y: CGFloat(lifted ? Tokens.Size.sliderKnobLift : Tokens.Size.hairline))
            .frame(width: knob, height: knob)
            .scaleEffect(lifted ? CGFloat(Tokens.Scale.sliderKnobLifted) : 1)
            .position(x: x, y: height / 2)
            .animation(appearance.motion(.spring(Tokens.Spring.knob)), value: active)
            .gesture(drag(which, scale: scale, width: width))
            .accessibilityLabel(which == .lower ? lowerLabel : upperLabel)
            .accessibilityValue(value(which == .lower ? lower : upper))
            .accessibilityAdjustableAction { direction in
                let current = which == .lower ? lower : upper
                let result = move(which, direction == .increment ? current + 1 : max(0, current - 1), lower, upper)
                lower = result.lower
                upper = result.upper
                onCommit()
            }
    }
}
