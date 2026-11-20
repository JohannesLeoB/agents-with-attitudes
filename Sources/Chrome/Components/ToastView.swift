import Design
import Shell
import SwiftUI

public struct ToastView: View {
    @Environment(\.appearance) private var appearance
    let message: Text
    let undoLabel: Text?
    let onUndo: (() -> Void)?
    let failed: Bool
    let lasts: Double?
    let onDismiss: () -> Void

    public init(message: Text, undoLabel: Text? = nil, onUndo: (() -> Void)? = nil, failed: Bool = false, lasts: Double? = nil,
                onDismiss: @escaping () -> Void) {
        self.message = message
        self.undoLabel = undoLabel
        self.onUndo = onUndo
        self.failed = failed
        self.lasts = lasts
        self.onDismiss = onDismiss
    }

    private var stay: Double {
        if failed { return Tokens.Duration.toastFail }
        if let lasts, onUndo != nil { return lasts }
        return onUndo == nil ? Tokens.Duration.toast : Tokens.Duration.toastUndo
    }

    public var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step12)) {
            if failed {
                Glyph(.alert)
                    .padding(.leading, -CGFloat(Tokens.Spacing.step4))
            }
            message.lineLimit(1).help(message)
            if let undoLabel, let onUndo {
                Button(action: onUndo) {
                    undoLabel
                        .lineLimit(1)
                        .fixedSize()
                        .typeStyle(Tokens.TextStyle.control)
                        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                        .frame(height: CGFloat(Tokens.Size.controlHeightSmall))
                        .ring(Capsule(), appearance.color(\.onInverse))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.trailing, -CGFloat(Tokens.Spacing.step8))
            }
        }
        .typeStyle(Tokens.TextStyle.caption)
        .foregroundStyle(appearance.color(\.onInverse))
        .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
        .frame(height: CGFloat(Tokens.Size.controlHeight))
        .background(Capsule().fill(appearance.color(\.inverse)))
        .shadowLayers(Capsule())
        .task(id: stay) {
            try? await Task.sleep(for: .seconds(stay))
            if !Task.isCancelled { onDismiss() }
        }
    }
}
