import Design
import SwiftUI

/// A section head that opens and closes what follows it; a click anywhere on the head toggles.
public struct FoldSection<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let text: Text
    let detail: Text?
    let open: Bool
    let toggle: () -> Void
    let content: Content

    public init(text: Text, detail: Text? = nil, open: Bool, toggle: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.text = text
        self.detail = detail
        self.open = open
        self.toggle = toggle
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHead(text: text, detail: detail) {
                Disclosure(open: open, help: "", content: { EmptyView() }, action: toggle)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: toggle)
            if open { content }
        }
    }
}
