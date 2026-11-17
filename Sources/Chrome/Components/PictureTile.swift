import AppKit
import Design
import Shell
import SwiftUI

public struct PictureTile: View {
    @Environment(\.appearance) private var appearance
    let image: NSImage?
    let figure: AnyView?
    let path: IconPath
    let title: Text
    let meta: Text?
    let badge: Text?
    let selected: Bool
    let faint: Bool
    @State private var hovering = false

    public init(image: NSImage?, glyph: Icon, title: Text, meta: Text? = nil, badge: Text? = nil, selected: Bool = false, faint: Bool = false) {
        self.init(image: image, path: glyph.path, title: title, meta: meta, badge: badge, selected: selected, faint: faint)
    }

    public init<Figure: View>(figure: Figure, title: Text, meta: Text? = nil, badge: Text? = nil, selected: Bool = false, faint: Bool = false) {
        self.init(image: nil, figure: AnyView(figure), path: Icon.configurator.path, title: title, meta: meta, badge: badge, selected: selected,
                  faint: faint)
    }

    public init(image: NSImage?, path: IconPath, title: Text, meta: Text? = nil, badge: Text? = nil, selected: Bool = false, faint: Bool = false) {
        self.init(image: image, figure: nil, path: path, title: title, meta: meta, badge: badge, selected: selected, faint: faint)
    }

    private init(image: NSImage?, figure: AnyView?, path: IconPath, title: Text, meta: Text?, badge: Text?, selected: Bool, faint: Bool) {
        self.image = image
        self.figure = figure
        self.path = path
        self.title = title
        self.meta = meta
        self.badge = badge
        self.selected = selected
        self.faint = faint
    }

    public var body: some View {
        let tile = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row), style: .continuous)
        let well = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.contextMenu), style: .continuous)
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            Color.clear
                .aspectRatio(CGFloat(Tokens.Ratio.imageTile), contentMode: .fit)
                .frame(maxWidth: .infinity)
                .overlay {
                    if let figure {
                        figure.padding(CGFloat(Tokens.Spacing.step8))
                    } else if let image {
                        Image(nsImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(well)
                    } else {
                        Glyph(path: path).foregroundStyle(appearance.color(\.inkTertiary))
                    }
                }
                .background(well.fill(appearance.color(\.lane)))
                .opacity(faint ? Tokens.Opacity.disabled : 1)
                .overlay(alignment: .bottomLeading) {
                    if let badge {
                        badge
                            .designText(\.inkSecondary, size: Tokens.TextSize.small)
                            .lineLimit(1)
                            .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                            .frame(height: CGFloat(Tokens.Size.chipHeight))
                            .background(Pill().fill(appearance.color(\.lane)))
                            .padding(CGFloat(Tokens.Spacing.step4))
                    }
                }
            VStack(alignment: .leading, spacing: 0) {
                title
                    .designText(faint ? \.inkTertiary : \.ink, size: Tokens.TextSize.body, weight: .medium)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(height: Raster.line, alignment: .leading)
                if let meta {
                    meta
                        .designText(\.inkTertiary, size: Tokens.TextSize.small)
                        .monospacedDigit()
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(height: Raster.line, alignment: .leading)
                }
            }
        }
        .padding(Raster.rowInset)
        .background(tile.fill(appearance.color(\.well)))
        .overlay(tile.strokeBorder(selected ? appearance.color(\.ink) : Color.clear, lineWidth: CGFloat(Tokens.Size.selectionRingWidth)))
        .offset(y: hovering ? -CGFloat(Tokens.Size.tileHoverLift) : 0)
        .contentShape(tile)
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
