import Design
import SwiftUI

public struct BlockNote: View {
    @Environment(\.appearance) private var appearance
    let text: Text

    public init(text: Text) {
        self.text = text
    }

    public var body: some View {
        text
            .typeStyle(Tokens.TextStyle.caption, line: Tokens.TextStyle.caption.lineHeight)
            .foregroundStyle(appearance.color(\.inkTertiary))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.vertical, CGFloat(Tokens.Spacing.step8))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
