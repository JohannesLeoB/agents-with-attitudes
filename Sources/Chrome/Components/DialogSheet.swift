import AppKit
import Design
import SwiftUI

/// A dialog with title, lead, content and a button row: a status on the left, extra buttons, then cancel or done and the action.
/// It is laid out like a lane: title and button row stand on the mark edge, the content brings its own edges (field rows,
/// notes and heads on the mark edge, lists, tiles and fields on the list inset).
public struct DialogSheet<Content: View, Status: View, Extras: View>: View {
    public enum Close: Sendable {
        case cancel
        case done
    }

    /// One of three fixed dialog sizes, or a page as large as the window allows; a tall dialog takes the size's height, else it fits its content.
    public enum Size: Sendable {
        case small, medium, large, page

        @MainActor var width: Double {
            switch self {
            case .small: Tokens.Size.dialogWidthSmall
            case .medium: Tokens.Size.dialogWidthMedium
            case .large: Tokens.Size.dialogWidthLarge
            case .page: Self.room.width
            }
        }

        @MainActor var height: Double {
            switch self {
            case .small: Tokens.Size.dialogHeightSmall
            case .medium: Tokens.Size.dialogHeightMedium
            case .large: Tokens.Size.dialogHeightLarge
            case .page: Self.room.height
            }
        }

        /// The window's content less a margin all round, for a sheet that shows a whole page.
        @MainActor private static var room: CGSize {
            let margin = 2 * Tokens.Spacing.step40
            guard let window = NSApp.mainWindow?.contentLayoutRect.size else {
                return CGSize(width: Tokens.Size.previewSheetWidth, height: Tokens.Size.previewSheetHeight)
            }
            return CGSize(width: window.width - margin, height: window.height - margin)
        }
    }

    @Environment(\.appearance) private var appearance
    let title: Text
    let lead: Text?
    let close: Close
    let action: Text?
    let enabled: Bool
    let size: Size
    let tall: Bool
    let onClose: () -> Void
    let onAction: () -> Void
    let content: Content
    let status: Status
    let extras: Extras

    public init(title: Text, lead: Text? = nil, close: Close = .cancel, action: Text? = nil, enabled: Bool = true, size: Size = .small,
                tall: Bool = false, onClose: @escaping () -> Void, onAction: @escaping () -> Void = {}, @ViewBuilder content: () -> Content,
                @ViewBuilder status: () -> Status, @ViewBuilder extras: () -> Extras) {
        self.title = title
        self.lead = lead
        self.close = close
        self.action = action
        self.enabled = enabled
        self.size = size
        self.tall = tall
        self.onClose = onClose
        self.onAction = onAction
        self.content = content()
        self.status = status()
        self.extras = extras()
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
            .padding(.horizontal, Raster.markEdge)
            content
                .frame(maxWidth: .infinity, maxHeight: tall ? .infinity : nil, alignment: .topLeading)
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                status
                Spacer(minLength: 0)
                extras
                TextButton(label: appearance.text(close == .cancel ? "common.cancel" : "common.done"), kind: .quiet, action: onClose)
                    .keyboardShortcut(.cancelAction)
                if let action {
                    TextButton(label: action, kind: .accent, disabled: !enabled, action: onAction)
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(.horizontal, Raster.markEdge)
        }
        .padding(.vertical, CGFloat(Tokens.Spacing.step20))
        .frame(width: CGFloat(size.width), height: tall ? CGFloat(size.height) : nil)
        .background(appearance.color(\.lane))
    }
}

extension DialogSheet where Status == EmptyView, Extras == EmptyView {
    public init(title: Text, lead: Text? = nil, close: Close = .cancel, action: Text? = nil, enabled: Bool = true, size: Size = .small,
                tall: Bool = false, onClose: @escaping () -> Void, onAction: @escaping () -> Void = {}, @ViewBuilder content: () -> Content) {
        self.init(title: title, lead: lead, close: close, action: action, enabled: enabled, size: size, tall: tall, onClose: onClose,
                  onAction: onAction, content: content, status: { EmptyView() }, extras: { EmptyView() })
    }
}
