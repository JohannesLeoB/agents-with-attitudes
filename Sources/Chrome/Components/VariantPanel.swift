import Design
import SwiftUI

public struct VariantPanel<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let title: Text
    let stage: Text
    let meta: Text
    let width: Double
    let content: Content

    public init(title: Text, stage: Text, meta: Text, width: Double, @ViewBuilder content: () -> Content) {
        self.title = title
        self.stage = stage
        self.meta = meta
        self.width = width
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step16)) {
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                title
                    .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
                StageChip(label: stage)
                Spacer(minLength: 0)
                meta
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .monospacedDigit()
            }
            content
        }
        .padding(CGFloat(Tokens.Spacing.step16))
        .frame(width: CGFloat(width), alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(appearance.color(\.sheet)))
    }
}
