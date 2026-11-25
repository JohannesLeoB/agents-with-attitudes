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
        GlassPanel(width: Tokens.Size.dialogWidthMedium, alignment: .top, top: CGFloat(Tokens.Size.glassSearchTop), scrimTap: close) {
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
        }
        .task {
            try? await Task.sleep(for: .seconds(Tokens.Duration.searchFocusDelay))
            focused = true
        }
    }
}
