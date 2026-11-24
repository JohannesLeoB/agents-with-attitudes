import Design
import Shell
import SwiftUI

public struct CardHeader<Face: View, Title: View, Meta: View, Trailing: View>: View {
    let front: Bool
    let ink: Color
    let inset: CGFloat
    let textEdge: CGFloat
    let dot: AlertDot?
    let depth: Int?
    let face: Face
    let title: Title
    let meta: Meta
    let trailing: Trailing

    /// The mark sits in the card's corner, concentric with it; the title keeps the text edge of the rows below.
    public init(front: Bool, ink: Color, inset: CGFloat = Raster.cornerInset, textEdge: CGFloat = Raster.textEdge, dot: AlertDot? = nil, depth: Int? = nil, @ViewBuilder mark: () -> Face,
                @ViewBuilder title: () -> Title, @ViewBuilder meta: () -> Meta, @ViewBuilder trailing: () -> Trailing) {
        self.front = front
        self.ink = ink
        self.inset = inset
        self.textEdge = textEdge
        self.dot = dot
        self.depth = depth
        face = mark()
        self.title = title()
        self.meta = meta()
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: Raster.gap) {
            Mark(ink: ink) { face }
                .overlay(alignment: .topTrailing) { if let dot { dot } }
                .padding(.trailing, textEdge - inset - Raster.mark - Raster.gap)
            title.layoutPriority(1)
            metaSlot
            trailing
        }
        .padding(.leading, inset)
        .padding(.trailing, CGFloat(Tokens.Size.headPadRight))
        .frame(height: Raster.head)
        .overlay(alignment: .bottom) {
            if front { Hairline() }
        }
    }

    @ViewBuilder
    private var metaSlot: some View {
        if let depth {
            meta
                .typeStyle(Tokens.TextStyle.caption)
                .foregroundStyle(ink)
                .lineLimit(1)
                .opacity(CardStackEngine.metaOpacity(depth: depth))
        } else {
            meta
        }
    }
}
