import AppKit
import Design
import SwiftUI

public struct CardLogo {
    let image: NSImage
    let ground: KeyPath<Colors, ColorValue>
    let side: CGFloat

    public init(image: NSImage, ground: KeyPath<Colors, ColorValue>, side: CGFloat) {
        self.image = image
        self.ground = ground
        self.side = side
    }
}

public struct CardHero: View {
    @Environment(\.appearance) private var appearance
    let title: String
    let sub: Text
    let mark: String
    let logo: CardLogo?

    public init(title: String, sub: Text, mark: String, logo: CardLogo? = nil) {
        self.title = title
        self.sub = sub
        self.mark = mark
        self.logo = logo
    }

    public var body: some View {
        HStack(spacing: Raster.markEdge) {
            if let logo {
                let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.contextMenu))
                Image(nsImage: logo.image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: logo.side, height: logo.side)
                    .frame(width: MarkSize.large.side, height: MarkSize.large.side)
                    .background(shape.fill(appearance.color(logo.ground)))
                    .clipShape(shape)
            } else {
                Mark(.text(mark), size: .large, shape: .square)
            }
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step2)) {
                Text(verbatim: title)
                    .font(.face(Tokens.TextSize.title, weight: Tokens.Weight.medium))
                    .lineHeight(Tokens.LineHeight.heading, size: Tokens.TextSize.title)
                    .foregroundStyle(appearance.color(\.ink))
                    .lineLimit(1)
                sub
                    .typeStyle(Tokens.TextStyle.caption)
                    .foregroundStyle(appearance.color(\.inkTertiary))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, CGFloat(Tokens.Spacing.step4))
        .padding(.horizontal, Raster.markEdge)
        .padding(.bottom, CGFloat(Tokens.Spacing.step12))
    }
}
