import Design
import Shell
import SwiftUI

public struct CardHeader<Face: View, Title: View, Meta: View, Trailing: View>: View {
    let front: Bool
    let ink: Color
    let inset: CGFloat
    let dot: AlertDot?
    let face: Face
    let title: Title
    let meta: Meta
    let trailing: Trailing

    public init(front: Bool, ink: Color, inset: CGFloat = Raster.markEdge, dot: AlertDot? = nil, @ViewBuilder mark: () -> Face,
                @ViewBuilder title: () -> Title, @ViewBuilder meta: () -> Meta, @ViewBuilder trailing: () -> Trailing) {
        self.front = front
        self.ink = ink
        self.inset = inset
        self.dot = dot
        face = mark()
        self.title = title()
        self.meta = meta()
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: Raster.gap) {
            Mark(ink: ink) { face }
                .overlay(alignment: .topTrailing) { if let dot { dot } }
                .padding(.trailing, Raster.markGap - Raster.gap)
            title.layoutPriority(1)
            meta
            trailing
        }
        .padding(.leading, inset)
        .padding(.trailing, CGFloat(Tokens.Size.headPadRight))
        .frame(height: Raster.head)
        .overlay(alignment: .bottom) {
            if front { Hairline() }
        }
    }
}
