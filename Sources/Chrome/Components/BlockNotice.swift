import Design
import Shell
import SwiftUI

public struct BlockNotice<Actions: View>: View {
    let kind: NoticeKind
    let title: Text
    let text: Text?
    let inverted: Bool
    let actions: Actions

    public init(kind: NoticeKind, title: Text, text: Text? = nil, inverted: Bool = false, @ViewBuilder actions: () -> Actions) {
        self.kind = kind
        self.title = title
        self.text = text
        self.inverted = inverted
        self.actions = actions()
    }

    public var body: some View {
        Notice(kind: kind, title: title, text: text, inverted: inverted) {
            Glyph(kind == .success ? .check : .alert)
        } actions: {
            actions
        }
        .padding(.horizontal, Raster.listInset)
        .padding(.vertical, CGFloat(Tokens.Spacing.step4))
    }
}

extension BlockNotice where Actions == EmptyView {
    public init(kind: NoticeKind, title: Text, text: Text? = nil, inverted: Bool = false) {
        self.init(kind: kind, title: title, text: text, inverted: inverted) { EmptyView() }
    }
}
