import Design
import SwiftUI

public struct ListingBlock: View {
    @Environment(\.appearance) private var appearance
    let lines: [String]

    public init(lines: [String]) {
        self.lines = lines
    }

    public var body: some View {
        Text(verbatim: lines.joined(separator: "\n"))
            .font(.face(Tokens.TextSize.small))
            .monospaced()
            .foregroundStyle(appearance.color(\.inkSecondary))
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.bottom, CGFloat(Tokens.Spacing.step8))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
