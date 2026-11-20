import Design
import Shell
import SwiftUI

public struct GlassSearch<Content: View>: View {
    @Environment(\.appearance) private var appearance
    @Binding var query: String
    let placeholder: Text
    let labelKey: String
    let move: (Bool) -> Void
    let choose: () -> Void
    let close: () -> Void
    let content: Content
    @FocusState private var focused: Bool

    public init(query: Binding<String>, placeholder: Text, labelKey: String, move: @escaping (Bool) -> Void, choose: @escaping () -> Void,
                close: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        _query = query
        self.placeholder = placeholder
        self.labelKey = labelKey
        self.move = move
        self.choose = choose
        self.close = close
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.glassSheet))
        ZStack(alignment: .top) {
            Rectangle()
                .fill(appearance.color(\.hover))
                .contentShape(Rectangle())
                .onTapGesture(perform: close)
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
                InputField(text: $query, placeholder: placeholder, labelKey: labelKey, focus: $focused) {
                    Glyph.small(.search).foregroundStyle(appearance.color(\.inkTertiary))
                }
                .padding(.horizontal, Raster.rowInset)
                .onSubmit(choose)
                .onKeyPress(.downArrow) {
                    move(true)
                    return .handled
                }
                .onKeyPress(.upArrow) {
                    move(false)
                    return .handled
                }
                .onKeyPress(.escape) {
                    close()
                    return .handled
                }
                content
            }
            .padding(CGFloat(Tokens.Spacing.step16))
            .frame(width: CGFloat(Tokens.Size.dialogWidthMedium))
            .frame(maxHeight: CGFloat(Tokens.Size.glassSheetMaxHeight))
            .glassEffect(.regular, in: shape)
            .shadowLayers(shape)
            .padding(.top, CGFloat(Tokens.Size.glassSearchTop))
            .padding(.horizontal, CGFloat(Tokens.Spacing.step24))
        }
        .transition(.opacity)
        .task {
            try? await Task.sleep(for: .seconds(Tokens.Duration.searchFocusDelay))
            focused = true
        }
    }
}
