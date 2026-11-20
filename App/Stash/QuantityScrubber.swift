import AppKit
import Chrome
import Core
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
        HStack(alignment: .firstTextBaseline, spacing: CGFloat(Tokens.Spacing.step8)) {
            Text(verbatim: Format.number(shown))
                .font(.face(Tokens.TextSize.display, weight: Tokens.Weight.light)).monospacedDigit()
                .foregroundStyle(appearance.color(preview < 0 ? \.signal : \.ink))
                .scaleEffect(dragging ? CGFloat(Tokens.Scale.grab) : settle, anchor: .leading)
                .contentTransition(.numericText(value: Double(shown)))
            Text(verbatim: item.unit).designText(\.inkTertiary, size: Tokens.TextSize.body)
            if preview != 0 {
                StageChip(label: Text(verbatim: StockSteps.signed(preview)), inverted: preview > 0, signal: preview < 0)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .contentShape(Rectangle())
        .onHover { inside in
            guard !disabled else { return }
            if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
        }
        .gesture(
            DragGesture(minimumDistance: CGFloat(Tokens.Size.dragStart))
                .onChanged { value in
                    guard !disabled else { return }
                    dragging = true
                    let raw = ScrubModel.delta(dx: value.translation.width)
                    let next = ScrubModel.constrained(raw, current: item.quantity)
                    if next != preview { withAnimation(appearance.motion(.snappy(duration: Tokens.Duration.short))) { preview = next } }
                }
                .onEnded { _ in
                    let delta = preview
                    dragging = false
                    settle = appearance.still ? 1 : CGFloat(Tokens.Scale.settle)
                    withAnimation(appearance.motion(.spring(Tokens.Spring.settle))) { settle = 1 }
                    withAnimation(appearance.motion(.snappy(duration: Tokens.Duration.toggle))) { preview = 0 }
                    if delta != 0 { commit(delta) }
                }
        )
        .animation(appearance.motion(.snappy(duration: Tokens.Duration.toggle)), value: preview)
        .help(appearance.text(disabled ? "stash.scrub.locked" : "stash.scrub.help"))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(appearance.text("stash.stock.title"))
        .accessibilityValue(Text(verbatim: item.quantityText))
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
