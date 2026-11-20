import Design
import SwiftUI

public struct DialogSheet<Content: View>: View {
    public enum Close: Sendable {
        case cancel
        case done
    }

    @Environment(\.appearance) private var appearance
    let title: Text
    let lead: Text?
    let close: Close
    let action: Text?
    let enabled: Bool
    let tall: Bool
    let onClose: () -> Void
    let onAction: () -> Void
    let content: Content

    public init(title: Text, lead: Text? = nil, close: Close = .cancel, action: Text? = nil, enabled: Bool = true, tall: Bool = false,
                onClose: @escaping () -> Void, onAction: @escaping () -> Void = {}, @ViewBuilder content: () -> Content) {
        self.title = title
        self.lead = lead
        self.close = close
        self.action = action
        self.enabled = enabled
        self.tall = tall
        self.onClose = onClose
        self.onAction = onAction
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step12)) {
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                title
                    .typeStyle(Tokens.TextStyle.title)
                    .foregroundStyle(appearance.color(\.ink))
                if let lead {
                    lead
                        .typeStyle(Tokens.TextStyle.caption)
                        .foregroundStyle(appearance.color(\.inkTertiary))
                        .lineLimit(1)
                }
            }
            content
                .frame(maxWidth: .infinity, maxHeight: tall ? .infinity : nil, alignment: .topLeading)
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                Spacer(minLength: 0)
                TextButton(label: appearance.text(close == .cancel ? "text.common.cancel" : "text.common.done"), kind: .quiet, action: onClose)
                    .keyboardShortcut(.cancelAction)
                if let action {
                    TextButton(label: action, kind: .accent, action: onAction)
                        .keyboardShortcut(.defaultAction)
                        .disabled(!enabled)
                }
            }
        }
        .padding(CGFloat(Tokens.Spacing.step20))
        .frame(width: CGFloat(Tokens.Size.sheetWidth), height: tall ? CGFloat(Tokens.Size.sheetHeight) : nil)
        .background(appearance.color(\.lane))
    }
}
