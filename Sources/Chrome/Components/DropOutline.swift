import Design
import SwiftUI

/// The frame a surface shows while files hover over it; when they land it swallows them once and fades.
public struct DropOutline: View {
    @Environment(\.appearance) private var appearance
    let targeted: Bool
    let landed: Int
    @State private var gulping = false

    public init(targeted: Bool, landed: Int) {
        self.targeted = targeted
        self.landed = landed
    }

    public var body: some View {
        RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
            .strokeBorder(appearance.color(\.focus), lineWidth: CGFloat(Tokens.Size.segmentStroke))
            .opacity(targeted || gulping ? 1 : 0)
            .keyframeAnimator(initialValue: 1.0, trigger: landed) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                if appearance.still {
                    LinearKeyframe(1.0, duration: 0)
                } else {
                    CubicKeyframe(Tokens.Scale.dropTarget, duration: Tokens.Duration.swallow * 0.1)
                    CubicKeyframe(Tokens.Scale.swallow, duration: Tokens.Duration.swallow * 0.3)
                    SpringKeyframe(1.0, duration: Tokens.Duration.swallow * 0.6, spring: .bouncy)
                }
            }
            .scaleEffect(targeted ? Tokens.Scale.dropTarget : 1)
            .animation(appearance.spring(Tokens.Spring.target), value: targeted)
            .allowsHitTesting(false)
            .onChange(of: landed) { _, _ in
                gulping = true
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(Tokens.Duration.swallow))
                    withAnimation(appearance.ease(Tokens.Duration.bloom)) { gulping = false }
                }
            }
    }
}
