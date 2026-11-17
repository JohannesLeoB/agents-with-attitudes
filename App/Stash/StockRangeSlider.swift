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
    private let handle: CGFloat = 18

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.step8) {
            GeometryReader { proxy in
                let width = max(proxy.size.width - handle, 1)
                let track = RangeTrack(width: width, maximum: scale, step: scale > 200 ? 5 : 1)
                let minX = track.position(of: range.minimum) + handle / 2
                let targetX = track.position(of: range.target) + handle / 2
                let quantityX = track.position(of: quantity) + handle / 2
                ZStack(alignment: .leading) {
                    Capsule().fill(appearance.color(\.lineStrong)).frame(height: 6)
                    if range.minimum > 0 {
                        Capsule().fill(appearance.color(\.signal).opacity(0.35)).frame(width: minX, height: 6)
                    }
                    if range.target > range.minimum {
                        Capsule().fill(appearance.color(\.ink).opacity(0.18)).frame(width: max(targetX - minX, 0), height: 6).offset(x: minX)
                    }
                    Rectangle().fill(quantity < range.minimum ? appearance.color(\.signal) : appearance.color(\.inkSecondary)).frame(width: 2, height: 16).offset(x: quantityX - 1)
                        .help("Bestand \(quantity) \(unit)")
                    knob(.minimum, x: minX, track: track, tint: appearance.color(\.signal))
                    if range.target > 0 || active == .target { knob(.target, x: targetX, track: track, tint: appearance.color(\.ink)) }
                    else { ghostTarget(track: track) }
                }
                .frame(height: 26)
                .coordinateSpace(name: "stockrange")
            }
            .frame(height: 26)
            HStack {
                Text(range.minimum == 0 ? "Kein Mindestbestand" : "Warnen unter \(range.minimum) \(unit)")
                Spacer(minLength: 8)
                Text(range.target == 0 ? "Kein Sollbestand" : "Auffüllen auf \(range.target) \(unit)")
            }
            .font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary)).monospacedDigit()
        }
    }

    private func knob(_ which: StockRange.Handle, x: CGFloat, track: RangeTrack, tint: Color) -> some View {
        Circle()
            .fill(appearance.color(\.sheet))
            .overlay(Circle().strokeBorder(tint, lineWidth: 2))
            .shadow(color: appearance.color(\.ghostShadow), radius: active == which ? 6 : 2, y: active == which ? 3 : 1)
            .frame(width: handle, height: handle)
            .scaleEffect(active == which ? 1.18 : 1)
            .position(x: x, y: 13)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: active)
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("stockrange"))
                    .onChanged { value in
                        active = which
                        let base = live ?? StockRange(minimum: minimum, target: target)
                        live = base.moving(which, to: track.value(at: value.location.x - handle / 2))
                    }
                    .onEnded { _ in
                        if let live { minimum = live.minimum; target = live.target }
                        live = nil
                        active = nil
                        onCommit()
                    }
            )
            .accessibilityLabel(which == .minimum ? "Mindestbestand" : "Sollbestand")
            .accessibilityValue("\(which == .minimum ? range.minimum : range.target) \(unit)")
            .accessibilityAdjustableAction { direction in
                let current = which == .minimum ? minimum : target
                let next = direction == .increment ? current + 1 : max(0, current - 1)
                let result = StockRange(minimum: minimum, target: target).moving(which, to: next)
                minimum = result.minimum; target = result.target
                onCommit()
            }
    }

    private func ghostTarget(track: RangeTrack) -> some View {
        Circle().strokeBorder(appearance.color(\.inkTertiary).opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            .frame(width: handle, height: handle)
            .position(x: track.width + handle / 2, y: 13)
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("stockrange"))
                    .onChanged { value in
                        active = .target
                        let base = live ?? StockRange(minimum: minimum, target: target)
                        live = base.moving(.target, to: track.value(at: value.location.x - handle / 2))
                    }
                    .onEnded { _ in
                        if let live { minimum = live.minimum; target = live.target }
                        live = nil; active = nil
                        onCommit()
                    }
            )
            .help("Sollbestand setzen: Griff nach links ziehen")
    }
}
