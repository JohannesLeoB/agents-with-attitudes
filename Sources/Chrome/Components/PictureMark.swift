import AppKit
import Design
import Shell
import SwiftUI

public struct PictureMark: View {
    @Environment(\.appearance) private var appearance
    let image: NSImage?
    let path: IconPath
    let side: Double
    let faint: Bool
    let inverted: Bool

    public init(image: NSImage?, glyph: Icon, side: Double = Tokens.Size.symbolSize, faint: Bool = false, inverted: Bool = false) {
        self.init(image: image, path: glyph.path, side: side, faint: faint, inverted: inverted)
    }

    public init(image: NSImage?, path: IconPath, side: Double = Tokens.Size.symbolSize, faint: Bool = false, inverted: Bool = false) {
        self.image = image
        self.path = path
        self.side = side
        self.faint = faint
        self.inverted = inverted
    }

    private var glyph: Glyph {
        side > Tokens.Size.symbolSize ? Glyph(path: path) : Glyph(path: path, size: SheetValues.smallIcon, stroke: SheetValues.smallIconStroke)
    }

    public var body: some View {
        let side = CGFloat(side)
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
                glyph
                    .foregroundStyle(appearance.color(InkSet.of(inverted).tertiary))
            }
        }
        .frame(width: side, height: side)
        .opacity(faint ? Tokens.Opacity.disabled : 1)
        .accessibilityHidden(true)
    }
}
