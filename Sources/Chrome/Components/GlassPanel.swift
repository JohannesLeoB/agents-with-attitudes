import Design
import SwiftUI

/// The glass panel over a dimmed window that GlassSheet and GlassSearch share: content on the mark edge, glass, shadow.
struct GlassPanel<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let width: Double
    let alignment: Alignment
    let top: CGFloat
    let scrimTap: () -> Void
    let content: Content

    init(width: Double, alignment: Alignment = .center, top: CGFloat = 0, scrimTap: @escaping () -> Void = {}, @ViewBuilder content: () -> Content) {
        self.width = width
        self.alignment = alignment
        self.top = top
        self.scrimTap = scrimTap
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.lane))
        ZStack(alignment: alignment) {
            Rectangle()
                .fill(appearance.color(\.hover))
                .contentShape(Rectangle())
                .onTapGesture(perform: scrimTap)
            content
                .padding(Raster.markEdge)
                .frame(width: CGFloat(width))
                .frame(maxHeight: CGFloat(Tokens.Size.glassSheetMaxHeight))
                .glassEffect(.regular, in: shape)
                .shadowLayers(shape)
                .padding(.top, top)
                .padding(.horizontal, CGFloat(Tokens.Spacing.step24))
                .padding(.vertical, alignment == .top ? 0 : CGFloat(Tokens.Spacing.step24))
        }
        .transition(.opacity)
    }
}
