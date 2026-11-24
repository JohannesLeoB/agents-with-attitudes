import Design
import Shell
import SwiftUI

public struct AddTile: View {
    @Environment(\.appearance) private var appearance
    let label: Text
    let layout: RowsLayout
    let size: OverviewSize
    let disabled: Bool
    let hot: Bool
    let action: () -> Void
    @State private var hovering = false

    public init(label: Text, layout: RowsLayout, size: OverviewSize = .small, disabled: Bool = false, hot: Bool = false,
                action: @escaping () -> Void) {
        self.label = label
        self.layout = layout
        self.size = size
        self.disabled = disabled
        self.hot = hot
        self.action = action
    }

    private var lit: Bool { (hovering || hot) && !disabled }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)) }

    public var body: some View {
        Group {
            switch layout {
            case .rows: row
            case .tiles: tile
            }
        }
        .opacity(disabled ? Tokens.Opacity.disabled : 1)
        .contentShape(shape)
        .onHover { hovering = $0 }
        .onTapGesture { if !disabled { action() } }
        .animation(appearance.ease(Tokens.Duration.tileHover), value: lit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if !disabled { action() } }
    }

    private var face: some View {
        HStack(spacing: Raster.markGap) {
            Mark(tone: lit ? \.ink : \.inkTertiary) { Glyph(.plus) }
            label
                .designText(lit ? \.ink : \.inkSecondary, Tokens.TextStyle.bodyEmphasis)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var row: some View {
        face
            .padding(.horizontal, Raster.rowInset)
            .frame(height: Raster.row)
            .ring(shape, lit ? appearance.color(\.lineStrong) : nil)
    }

    private var tile: some View {
        VStack(alignment: .leading, spacing: 0) {
            face
                .padding(.leading, Raster.rowInset)
                .padding(.trailing, CGFloat(Tokens.Size.headPadRight))
                .padding(.vertical, CGFloat(Tokens.Spacing.step8))
                .frame(minHeight: Raster.head)
            if size.fitsContent {
                Text(verbatim: "")
                    .designText(\.ink)
                    .lineLimit(Tokens.Count.overviewTitleLines, reservesSpace: true)
                    .padding(.top, CGFloat(Tokens.Spacing.step4))
                    .padding(.bottom, CGFloat(Tokens.Size.edge))
                    .accessibilityHidden(true)
            } else {
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: size.fitsContent ? nil : CGFloat(size.tileHeight), alignment: .top)
        .frame(maxHeight: size.fitsContent ? .infinity : nil, alignment: .top)
        .background(shape.fill(lit ? appearance.color(\.hover) : Color.clear))
        .ring(shape, appearance.color(lit ? \.lineStrong : \.line))
    }
}
