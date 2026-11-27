import Design
import SwiftUI

public struct ValueField: View {
    @Environment(\.appearance) private var appearance
    @Binding var text: String
    let labelKey: String
    let prompt: Text?
    let fit: TextFit
    let onEnd: (() -> Void)?
    let onSubmit: (() -> Void)?
    @FocusState private var focused: Bool

    public init(text: Binding<String>, labelKey: String, prompt: Text? = nil, fit: TextFit = .wrap, onEnd: (() -> Void)? = nil,
                onSubmit: (() -> Void)? = nil) {
        self._text = text
        self.labelKey = labelKey
        self.prompt = prompt
        self.fit = fit
        self.onEnd = onEnd
        self.onSubmit = onSubmit
    }

    public var body: some View {
        Group {
            if fit == .wrap {
                field(.vertical).lineLimit(1...2)
            } else {
                line
            }
        }
        .frame(minHeight: CGFloat(Tokens.Size.controlHeight))
    }

    private var resting: Bool { !focused && !text.isEmpty }

    private var line: some View {
        ZStack(alignment: .trailing) {
            if fit == .whole {
                shown.hidden()
            }
            field(.horizontal).opacity(resting ? 0 : 1)
            if resting {
                shown
                    .truncationMode(.middle)
                    .help(text)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .contentShape(Rectangle())
                    .onTapGesture { focused = true }
            }
        }
        .fixedSize(horizontal: fit == .whole, vertical: false)
    }

    private var shown: some View {
        Text(verbatim: text)
            .lineLimit(1)
            .typeStyle(Tokens.TextStyle.body)
            .foregroundStyle(appearance.color(\.ink))
    }

    private func field(_ axis: Axis) -> some View {
        TextField(text: $text, prompt: prompt?.foregroundStyle(appearance.color(\.inkTertiary)), axis: axis) { appearance.text(labelKey) }
            .textFieldStyle(.plain)
            .focused($focused)
            .onSubmit { (onSubmit ?? onEnd)?() }
            .onChange(of: focused) { _, now in if !now { onEnd?() } }
            .multilineTextAlignment(.trailing)
            .typeStyle(Tokens.TextStyle.body)
            .foregroundStyle(appearance.color(\.ink))
            .autocorrectionDisabled()
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
}
