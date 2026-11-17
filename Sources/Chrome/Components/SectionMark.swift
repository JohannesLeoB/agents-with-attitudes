import Design
import SwiftUI

public struct SectionMark: View {
    @Environment(\.appearance) private var appearance
    let label: Text
    let detail: Text?

    public init(label: Text, detail: Text? = nil) {
        self.label = label
        self.detail = detail
    }

    public var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            label
                .typeStyle(Tokens.TextStyle.mark)
                .foregroundStyle(appearance.color(\.inkTertiary))
                .lineLimit(1)
            Spacer(minLength: 0)
            if let detail {
                detail
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .padding(.top, CGFloat(Tokens.Spacing.step8))
        .frame(height: CGFloat(Tokens.Spacing.step36), alignment: .bottom)
    }
}
