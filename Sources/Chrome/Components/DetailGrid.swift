import Design
import SwiftUI

public struct DetailGridItem: Identifiable {
    public let id: String
    let label: Text
    let value: Text

    public init(id: String, label: Text, value: Text) {
        self.id = id
        self.label = label
        self.value = value
    }
}

public struct DetailGrid: View {
    @Environment(\.appearance) private var appearance
    let items: [DetailGridItem]

    public init(items: [DetailGridItem]) {
        self.items = items
    }

    public var body: some View {
        let column = GridItem(.adaptive(minimum: CGFloat(Tokens.Size.fieldLabelMinWidth)), spacing: CGFloat(Tokens.Spacing.step16),
                              alignment: .topLeading)
        LazyVGrid(columns: [column], alignment: .leading, spacing: CGFloat(Tokens.Spacing.step12)) {
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step2)) {
                    item.label
                        .designText(\.inkTertiary, size: Tokens.TextSize.small)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(item.label)
                    item.value
                        .designText(\.ink, size: Tokens.TextSize.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
        .padding(.vertical, CGFloat(Tokens.Spacing.step8))
    }
}
