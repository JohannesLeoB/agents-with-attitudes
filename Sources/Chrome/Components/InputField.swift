import Design
import SwiftUI

public struct InputField<Trailing: View>: View {
    @Environment(\.appearance) private var appearance
    @Binding var text: String
    let placeholder: Text?
    let labelKey: String
    let secret: Bool
    let focus: FocusState<Bool>.Binding?
    let trailing: Trailing

    public init(text: Binding<String>, placeholder: Text?, labelKey: String, secret: Bool = false,
                focus: FocusState<Bool>.Binding? = nil, @ViewBuilder trailing: () -> Trailing) {
        self._text = text
        self.placeholder = placeholder
        self.labelKey = labelKey
        self.secret = secret
        self.focus = focus
        self.trailing = trailing()
    }

    public var body: some View {
        FieldLayout {
            field
            trailing
        }
        .frame(height: CGFloat(Tokens.Size.controlHeight))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(appearance.color(\.ink))
                .frame(height: CGFloat(Tokens.Size.hairline))
        }
    }

    private var field: some View {
        EntryField(text: $text, prompt: placeholder, labelKey: labelKey, secret: secret, focus: focus, equals: true)
    }
}

private struct FieldLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        return CGSize(width: proposal.width ?? subviews.reduce(0) { $0 + $1.sizeThatFits(.unspecified).width }, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let field = subviews.first else { return }
        let gap = CGFloat(Tokens.Spacing.step8)
        var width: CGFloat = 0
        if subviews.count > 1 {
            let trailing = subviews[1]
            width = min(trailing.sizeThatFits(.unspecified).width, bounds.width * Tokens.Ratio.fieldTrailingMax)
            if width > 0 {
                trailing.place(at: CGPoint(x: bounds.maxX - width, y: bounds.midY), anchor: .leading,
                               proposal: ProposedViewSize(width: width, height: bounds.height))
            }
        }
        let rest = bounds.width - (width > 0 ? width + gap : 0)
        field.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(width: rest, height: bounds.height))
    }
}

extension InputField where Trailing == EmptyView {
    public init(text: Binding<String>, placeholder: Text?, labelKey: String, secret: Bool = false, focus: FocusState<Bool>.Binding? = nil) {
        self.init(text: text, placeholder: placeholder, labelKey: labelKey, secret: secret, focus: focus) { EmptyView() }
    }
}
