import Design
import SwiftUI

public struct SectionHead<Accessory: View>: View {
    @Environment(\.appearance) private var appearance
    let text: Text
    let detail: Text?
    let accessory: Accessory

    public init(text: Text, detail: Text? = nil, @ViewBuilder accessory: () -> Accessory) {
        self.text = text
        self.detail = detail
        self.accessory = accessory()
    }

    public var body: some View {
        HStack(spacing: Raster.gap) {
            text
                .designText(\.inkTertiary, size: Tokens.TextSize.small)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let detail {
                detail
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
            }
            accessory
        }
        .padding(.horizontal, Raster.rowInset)
        .padding(.bottom, Raster.contentTop)
        .frame(maxWidth: .infinity, minHeight: Raster.section, maxHeight: Raster.section, alignment: .bottom)
        .accessibilityAddTraits(.isHeader)
    }
}

extension SectionHead where Accessory == EmptyView {
    public init(text: Text, detail: Text? = nil) {
        self.init(text: text, detail: detail) { EmptyView() }
    }
}
