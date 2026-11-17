import AppKit
import Chrome
import Design
import Stash
import SwiftUI

struct QuantityScrubber: View {
    @Environment(\.appearance) private var appearance
    let item: Item
    let disabled: Bool
    let commit: (Int) -> Void

    @State private var preview = 0
    @State private var dragging = false
    @State private var settle: CGFloat = 1

    private var shown: Int { item.quantity + preview }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.step8) {
            Text(StashText.grouped(shown))
                .font(.face(34, weight: Tokens.Weight.light)).monospacedDigit()
                .foregroundStyle(preview == 0 ? appearance.color(\.ink) : (preview > 0 ? appearance.color(\.ink) : appearance.color(\.signal)))
                .scaleEffect(dragging ? 1.06 : settle, anchor: .leading)
                .contentTransition(.numericText(value: Double(shown)))
            Text(item.unit).font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.inkTertiary))
            if preview != 0 {
                Text(preview > 0 ? "+\(preview)" : "\(preview)").font(.face(Tokens.TextSize.small, weight: Tokens.Weight.medium)).monospacedDigit()
                    .foregroundStyle(appearance.color(\.onInverse)).padding(.horizontal, 6).frame(height: 18)
                    .background(preview > 0 ? appearance.color(\.inverse) : appearance.color(\.signal), in: Capsule())
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .contentShape(Rectangle())
        .onHover { inside in
            guard !disabled else { return }
            if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
        }
        .gesture(
            DragGesture(minimumDistance: 4)
                .onChanged { value in
                    guard !disabled else { return }
                    dragging = true
                    let raw = ScrubModel.delta(dx: value.translation.width)
                    let next = ScrubModel.constrained(raw, current: item.quantity)
                    if next != preview { withAnimation(.snappy(duration: 0.12)) { preview = next } }
                }
                .onEnded { _ in
                    let delta = preview
                    dragging = false
                    settle = 1.12
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.45)) { settle = 1 }
                    withAnimation(.snappy(duration: 0.2)) { preview = 0 }
                    if delta != 0 { commit(delta) }
                }
        )
        .animation(.snappy(duration: 0.2), value: preview)
        .help(disabled ? "Bestand ist gesperrt" : "Nach links oder rechts ziehen, um den Bestand zu ändern")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bestand")
        .accessibilityValue("\(item.quantity) \(item.unit)")
        .accessibilityAdjustableAction { direction in
            guard !disabled else { return }
            switch direction {
            case .increment: commit(1)
            case .decrement: if item.quantity > 0 { commit(-1) }
            @unknown default: break
            }
        }
    }
}
