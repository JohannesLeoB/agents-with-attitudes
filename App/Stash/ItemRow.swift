import AppKit
import Chrome
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct ItemRow: View {
    @Environment(\.appearance) private var appearance
    @Environment(StashState.self) private var app
    @Environment(\.modelContext) private var context
    let item: Item
    let order: [Int]

    var body: some View {
        let picked = app.picked.contains(item.position)
        let selected = app.selectedPosition == item.position && !picked
        let tone = InkSet.of(selected)
        RichRow(selected: selected, marked: picked, separated: !selected && !picked) {
            Group {
                if picked {
                    Mark(fill: .filled) { Glyph(.tick) }
                        .frame(width: CGFloat(Tokens.Size.pictureRow), height: CGFloat(Tokens.Size.pictureRow))
                } else {
                    ItemThumbnail(item: item, images: app.images, side: Tokens.Size.pictureRow) {
                        PictureMark(image: $0, path: item.glyph, side: Tokens.Size.pictureRow, inverted: selected)
                    }
                }
            }
            .padding(.vertical, CGFloat(Tokens.Spacing.step4))
        } title: {
            Text(verbatim: item.title(appearance))
                .designText(tone.primary, Tokens.TextStyle.bodyEmphasis)
                .lineLimit(1)
                .truncationMode(.tail)
        } meta: {
            Text(verbatim: item.countText(appearance))
                .designText(item.isBelowMinimum && !selected ? \.signal : tone.tertiary, Tokens.TextStyle.caption)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        } lines: {
            Text(verbatim: item.placeLine(appearance))
                .designText(tone.secondary, Tokens.TextStyle.caption)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(height: Raster.line, alignment: .leading)
        } actions: {
            RowActions {
                RowAction(help: appearance.string("stash.item.less"), glyph: .minus) { nudge(-1) }
                RowAction(help: appearance.string("stash.item.more"), glyph: .plus) { nudge(1) }
                RowAction(help: appearance.string("shell.action.open"), glyph: .expand) { choose(open: true) }
            }
        }
        .onTapGesture { tap() }
        .simultaneousGesture(TapGesture(count: 2).onEnded { if NSEvent.modifierFlags.intersection([.shift, .command]).isEmpty { choose(open: true) } })
        .itemDraggable(item, images: app.images)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { choose(open: false) }
    }

    private func tap() {
        let keys = NSEvent.modifierFlags
        if keys.contains(.shift) {
            app.pickRange(to: item.position, in: order)
        } else if keys.contains(.command) {
            app.pick(item.position)
        } else {
            choose(open: false)
        }
    }

    private func nudge(_ delta: Int) {
        StockNudge.run(item, by: delta, app: app, context: context, appearance: appearance)
    }

    private func choose(open: Bool) {
        app.select(item.position)
        app.reveal(open)
    }
}
