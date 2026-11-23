import Design
import SwiftUI

public struct BlockNote: View {
    @Environment(\.appearance) private var appearance
    let text: Text
    let inList: Bool

    /// `inList` lines the note up with rows and section heads when it stands inside a list that has its own inset.
    public init(text: Text, inList: Bool = false) {
        self.text = text
        self.inList = inList
    }

    public var body: some View {
        text
            .typeStyle(Tokens.TextStyle.caption, line: Tokens.TextStyle.caption.lineHeight)
            .foregroundStyle(appearance.color(\.inkTertiary))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, inList ? Raster.rowInset : Raster.markEdge)
            .padding(.vertical, CGFloat(Tokens.Spacing.step8))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
