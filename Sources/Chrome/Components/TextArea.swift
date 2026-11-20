import Design
import SwiftUI

public struct TextArea: View {
    @Environment(\.appearance) private var appearance
    @Binding var text: String
    let label: Text

    public init(text: Binding<String>, label: Text) {
        self._text = text
        self.label = label
    }

    public var body: some View {
        TextEditor(text: $text)
            .scrollContentBackground(.hidden)
            .font(.face(Tokens.TextSize.body))
            .foregroundStyle(appearance.color(\.ink))
            .accessibilityLabel(label)
            .padding(.vertical, CGFloat(Tokens.Spacing.step8))
            .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
            .frame(minHeight: CGFloat(Tokens.Size.textAreaMinHeight))
            .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.notice)).fill(appearance.color(\.well)))
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.top, CGFloat(Tokens.Spacing.step4))
            .padding(.bottom, CGFloat(Tokens.Spacing.step8))
    }
}
