import Design
import Shell
import SwiftUI

public struct GlassSheet<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let mark: Text
    let title: Text
    let action: Text
    let onAction: () -> Void
    let content: Content

    public init(mark: Text, title: Text, action: Text, onAction: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.mark = mark
        self.title = title
        self.action = action
        self.onAction = onAction
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.glassSheet))
        ZStack {
            Rectangle()
                .fill(appearance.color(\.hover))
                .contentShape(Rectangle())
                .onTapGesture {}
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step16)) {
                VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                    mark
                        .typeStyle(Tokens.TextStyle.mark)
                        .foregroundStyle(appearance.color(\.inkTertiary))
                    title
                        .typeStyle(Tokens.TextStyle.title)
                        .foregroundStyle(appearance.color(\.ink))
                }
                ViewThatFits(in: .vertical) {
                    column
                    ScrollView { column }
                }
                HStack {
                    Spacer(minLength: 0)
                    TextButton(label: action, kind: .accent, action: onAction)
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(CGFloat(Tokens.Spacing.step24))
            .frame(width: CGFloat(Tokens.Size.dialogWidthSmall))
            .frame(maxHeight: CGFloat(Tokens.Size.glassSheetMaxHeight))
            .glassEffect(.regular, in: shape)
            .shadowLayers(shape)
            .padding(CGFloat(Tokens.Spacing.step24))
        }
        .transition(.opacity)
    }

    private var column: some View {
        content.frame(maxWidth: .infinity, alignment: .leading)
    }
}
