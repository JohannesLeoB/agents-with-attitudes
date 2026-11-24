import Design
import SwiftUI

/// A field laid on a drawing surface, on the lane's ground so it reads above the drawing; digits keep their width.
public struct CanvasField: View {
    @Environment(\.appearance) private var appearance
    @Binding var text: String
    let placeholder: Text?
    let labelKey: String
    let focus: FocusState<Bool>.Binding
    let width: CGFloat

    public init(text: Binding<String>, placeholder: Text? = nil, labelKey: String, focus: FocusState<Bool>.Binding, width: CGFloat = 0) {
        _text = text
        self.placeholder = placeholder
        self.labelKey = labelKey
        self.focus = focus
        self.width = width
    }

    public var body: some View {
        InputField(text: $text, placeholder: placeholder, labelKey: labelKey, focus: focus)
            .monospacedDigit()
            .frame(width: max(width, CGFloat(Tokens.Size.inlineFieldMinWidth)))
            .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
            .background(appearance.color(\.lane))
    }
}
