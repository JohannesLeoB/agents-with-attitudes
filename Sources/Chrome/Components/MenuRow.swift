import AppKit
import Carbon.HIToolbox
import Design
import Shell
import SwiftUI

public struct MenuRow: View {
    @Environment(\.appearance) private var appearance
    let row: MenuItem
    let highlighted: Bool
    let inverted: Bool
    @State private var hovering = false

    public init(row: MenuItem, highlighted: Bool = false, inverted: Bool = false) {
        self.row = row
        self.highlighted = highlighted
        self.inverted = inverted
    }

    public var body: some View {
        let ink = InkSet.of(inverted)
        Button(action: row.action) {
            HStack(spacing: CGFloat(Tokens.Size.menuRowGap)) {
                Group {
                    if let glyph = row.glyph {
                        Glyph.small(glyph)
                            .foregroundStyle(appearance.color(ink.tertiary))
                    } else if row.checked {
                        Glyph.small(.check)
                            .foregroundStyle(appearance.color(ink.primary))
                    }
                }
                .frame(width: CGFloat(Tokens.Spacing.step12))
                row.label
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(row.label)
                    .typeStyle(Tokens.TextStyle.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let meta = row.meta {
                    meta
                        .typeStyle(Tokens.TextStyle.caption)
                        .foregroundStyle(appearance.color(ink.tertiary))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            .foregroundStyle(appearance.color(row.danger ? \.signal : ink.primary))
            .padding(.horizontal, CGFloat(Tokens.Size.menuRowPadding))
            .frame(height: CGFloat(Tokens.Size.menuRowHeight))
            .background(
                RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.menuRow))
                    .fill(hovering || highlighted ? appearance.color(inverted ? \.inverseHot : \.hover) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
