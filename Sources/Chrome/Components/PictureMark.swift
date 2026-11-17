import AppKit
import Design
import Shell
import SwiftUI

public struct PictureMark: View {
    @Environment(\.appearance) private var appearance
    let image: NSImage?
    let glyph: Icon
    let faint: Bool
    let inverted: Bool

    public init(image: NSImage?, glyph: Icon, faint: Bool = false, inverted: Bool = false) {
        self.image = image
        self.glyph = glyph
        self.faint = faint
        self.inverted = inverted
    }

    public var body: some View {
        let side = Raster.mark
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.contextMenu), style: .continuous)
        ZStack {
            shape.fill(appearance.color(inverted ? \.onInverseLine : \.well))
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: side, height: side)
                    .clipShape(shape)
            } else {
                Glyph.small(glyph).foregroundStyle(appearance.color(InkSet.of(inverted).tertiary))
            }
        }
        .frame(width: side, height: side)
        .opacity(faint ? Tokens.Opacity.disabled : 1)
        .accessibilityHidden(true)
    }
}
