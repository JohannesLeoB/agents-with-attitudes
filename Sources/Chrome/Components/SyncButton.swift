import Design
import SwiftUI

public struct SyncButton: View {
    @Environment(\.appearance) private var appearance
    let face: String
    let syncing: Bool
    let failed: Bool
    let action: () -> Void
    @State private var turn = 0.0

    private static let arcStart = Tokens.Glyph.syncArcStart
    private static let sweep = Tokens.Glyph.syncSweep
    private static let errorArc = Tokens.Glyph.syncErrorArc

    public init(face: String, syncing: Bool, failed: Bool, action: @escaping () -> Void) {
        self.face = face
        self.syncing = syncing
        self.failed = failed
        self.action = action
    }

    public var body: some View {
        let title = syncing ? "sync.working" : failed ? "sync.failed" : "sync.fresh"
        let ring = CGFloat(Tokens.Size.symbolSize)
        let line = CGFloat(Tokens.Size.hairline)
        Button(action: run) {
            ZStack {
                Text(verbatim: face)
                    .typeStyle(Tokens.TextStyle.markSmall)
                Circle()
                    .strokeBorder(.foreground, lineWidth: line)
                    .opacity(Tokens.Opacity.ringOnColor)
                Circle()
                    .inset(by: line / 2)
                    .trim(from: 0, to: failed ? CGFloat(Self.errorArc) : 1)
                    .stroke(failed ? AnyShapeStyle(appearance.color(\.signal)) : AnyShapeStyle(.foreground), lineWidth: line)
                    .rotationEffect(.degrees(Self.arcStart + turn))
            }
            .frame(width: ring, height: ring)
            .padding(.horizontal, CGFloat(Tokens.Size.capsuleMarkInset))
            .frame(width: CGFloat(Tokens.Size.syncButtonWidth), height: CGFloat(Tokens.Size.syncButtonHeight), alignment: .trailing)
            .foregroundStyle(appearance.color(\.onInverse))
            .background(Capsule().fill(appearance.color(\.inverse)))
            .overlay(alignment: .topLeading) {
                if failed {
                    AlertDot()
                        .padding(.top, CGFloat(Tokens.Size.capsuleMarkInset))
                        .padding(.leading, CGFloat(Tokens.Spacing.step12))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .shadowLayers(Capsule())
        .dwellHint(title)
        .accessibilityLabel(appearance.text(title))
    }

    private func run() {
        guard !syncing else { return }
        if let spin = appearance.ease(Tokens.Duration.syncSpin) {
            withAnimation(spin) { turn += Self.sweep }
        }
        action()
    }
}
