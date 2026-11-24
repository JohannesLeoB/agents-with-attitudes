import Design
import SwiftUI

/// The head of a section that opens and closes; a click anywhere on it toggles. The accessory stands before the chevron.
public struct FoldHead<Accessory: View>: View {
    let text: Text
    let detail: Text?
    let open: Bool
    let help: String
    let toggle: () -> Void
    let accessory: Accessory

    public init(text: Text, detail: Text? = nil, open: Bool, help: String = "", toggle: @escaping () -> Void,
                @ViewBuilder accessory: () -> Accessory) {
        self.text = text
        self.detail = detail
        self.open = open
        self.help = help
        self.toggle = toggle
        self.accessory = accessory()
    }

    public var body: some View {
        SectionHead(text: text, detail: detail) {
            HStack(spacing: Raster.gap) {
                accessory
                Disclosure(open: open, help: help, content: { EmptyView() }, action: toggle)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: toggle)
    }
}

extension FoldHead where Accessory == EmptyView {
    public init(text: Text, detail: Text? = nil, open: Bool, help: String = "", toggle: @escaping () -> Void) {
        self.init(text: text, detail: detail, open: open, help: help, toggle: toggle) { EmptyView() }
    }
}

/// A FoldHead together with the content it opens, for sections whose open state the caller keeps.
public struct FoldSection<Content: View>: View {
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
            FoldHead(text: text, detail: detail, open: open, toggle: toggle)
                .padding(.horizontal, inset)
            if open { content }
        }
    }
}
