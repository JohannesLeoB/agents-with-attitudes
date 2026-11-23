import Design
import SwiftUI

/// A section head that opens and closes what follows it; a click anywhere on the head toggles.
public struct FoldSection<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let text: Text
    let detail: Text?
    let open: Bool
    let toggle: () -> Void
    let inset: CGFloat
    let content: Content

    /// `inset` lines the head up with section heads inside a list when the section itself stands outside it.
    public init(text: Text, detail: Text? = nil, open: Bool, inset: CGFloat = 0, toggle: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.text = text
        self.detail = detail
        self.open = open
        self.inset = inset
        self.toggle = toggle
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHead(text: text, detail: detail) {
                Disclosure(open: open, help: "", content: { EmptyView() }, action: toggle)
            }
            .padding(.horizontal, inset)
            .contentShape(Rectangle())
            .onTapGesture(perform: toggle)
            if open { content }
        }
    }
}
