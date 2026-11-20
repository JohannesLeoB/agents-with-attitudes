import AppKit
import Design
import SwiftUI

public struct EntryField<Focus: Hashable>: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.pillRoom) private var room
    @Binding var text: String
    let prompt: Text?
    let labelKey: String
    let secret: Bool
    let alignment: TextAlignment
    let contentType: NSTextContentType?
    let focus: FocusState<Focus>.Binding?
    let focusValue: Focus
    let onSubmit: (() -> Void)?

    public init(text: Binding<String>, prompt: Text?, labelKey: String, secret: Bool = false, alignment: TextAlignment = .leading,
                contentType: NSTextContentType? = nil, focus: FocusState<Focus>.Binding?, equals focusValue: Focus,
                onSubmit: (() -> Void)? = nil) {
        self._text = text
        self.prompt = prompt
        self.labelKey = labelKey
        self.secret = secret
        self.alignment = alignment
        self.contentType = contentType
        self.focus = focus
        self.focusValue = focusValue
        self.onSubmit = onSubmit
    }

    public var body: some View {
        Group {
            if secret {
                SecureField(text: $text, prompt: prompt) { appearance.text(labelKey) }
            } else {
                TextField(text: $text, prompt: prompt) { appearance.text(labelKey) }
            }
        }
        .textFieldStyle(.plain)
        .textContentType(contentType)
        .multilineTextAlignment(alignment)
        .font(.face(Tokens.TextSize.body))
        .foregroundStyle(appearance.color(\.ink))
        .autocorrectionDisabled()
        .accessibilityLabel(appearance.text(labelKey))
        .modifier(EntryBehaviour(focus: focus, focusValue: focusValue, onSubmit: onSubmit, fills: alignment == .trailing,
                                 idealWidth: room.map { $0 * CGFloat(Tokens.Ratio.fieldValueMax) }))
    }
}

private struct EntryBehaviour<Focus: Hashable>: ViewModifier {
    let focus: FocusState<Focus>.Binding?
    let focusValue: Focus
    let onSubmit: (() -> Void)?
    let fills: Bool
    let idealWidth: CGFloat?

    func body(content: Content) -> some View {
        let sized = Group {
            if fills {
                content.frame(idealWidth: idealWidth, maxWidth: .infinity)
            } else {
                content
            }
        }
        let submitting = Group {
            if let onSubmit {
                sized.onSubmit(onSubmit)
            } else {
                sized
            }
        }
        if let focus {
            submitting.focused(focus, equals: focusValue)
        } else {
            submitting
        }
    }
}
