import Chrome
import Design
import Shell
import SwiftUI

private struct HintLayer: ViewModifier {
    @Environment(\.appearance) private var appearance

    func body(content: Content) -> some View {
        content.overlayPreferenceValue(HintPreference.self, alignment: .topLeading) { hint in
            ZStack(alignment: .topLeading) {
                if let hint {
                    appearance.text(hint.key)
                        .font(.face(Tokens.TextSize.small))
                        .lineHeight(Tokens.LineHeight.body * Tokens.TextSize.small, size: Tokens.TextSize.small)
                        .foregroundStyle(appearance.color(\.onInverse))
                        .frame(maxWidth: CGFloat(Tokens.Size.hintMaxWidth), alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, CGFloat(Tokens.Spacing.step4))
                        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                        .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.field)).fill(appearance.color(\.inverse)))
                        .fixedSize()
                        .offset(x: hint.point.x, y: hint.point.y)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .allowsHitTesting(false)
            .animation(appearance.ease(Tokens.Duration.hover), value: hint != nil)
        }
    }
}

extension View {
    func dwellHintLayer() -> some View {
        modifier(HintLayer())
    }
}

private struct DwellHint: ViewModifier {
    let key: String
    let focused: Bool
    @Environment(\.appearance) private var appearance
    @State private var pointer: CGPoint?
    @State private var anchor: CGPoint?
    @State private var shown: CGPoint?
    @State private var dwelling = 0
    @State private var place = CGRect.zero

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Frame.space)) } action: { place = $0 }
            .onChange(of: focused) { _, now in
                shown = now ? CGPoint(x: place.width + CGFloat(Tokens.Spacing.step8), y: 0) : nil
            }
            .onContinuousHover { phase in
                switch phase {
                case .active(let point): move(point)
                case .ended: reset(nil)
                }
            }
            .eventMonitor([.leftMouseDown, .leftMouseDragged, .rightMouseDown, .keyDown, .scrollWheel], active: pointer != nil || shown != nil) { _ in
                reset(pointer)
                return false
            }
            .task(id: dwelling) { await dwell() }
            .preference(key: HintPreference.self, value: shown.map { HintPreference.Hint(key: key, point: CGPoint(x: place.minX + $0.x, y: place.minY + $0.y)) })
    }

    private func move(_ point: CGPoint) {
        pointer = point
        guard let anchor, hypot(point.x - anchor.x, point.y - anchor.y) <= CGFloat(Tokens.Size.hintRadius) else {
            anchor = point
            dwelling += 1
            return
        }
    }

    private func dwell() async {
        guard pointer != nil, shown == nil else { return }
        try? await Task.sleep(for: .seconds(Tokens.Duration.hintDwell))
        guard !Task.isCancelled, shown == nil, let pointer else { return }
        shown = CGPoint(x: pointer.x + CGFloat(Tokens.Spacing.step12), y: pointer.y + CGFloat(Tokens.Spacing.step16))
    }

    private func reset(_ point: CGPoint?) {
        pointer = point
        anchor = point
        shown = nil
        dwelling += 1
    }
}

extension View {
    func dwellHint(_ key: String, focused: Bool = false) -> some View {
        modifier(DwellHint(key: key, focused: focused))
    }
}
