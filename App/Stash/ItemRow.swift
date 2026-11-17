import Chrome
import Design
import Shell
import Stash
import SwiftUI

struct ItemRow: View {
    @Environment(\.appearance) private var appearance
    @Environment(AppState.self) private var app
    let item: Item

    var body: some View {
        let selected = app.selectedPosition == item.position
        let tone = InkSet.of(selected)
        RichRow(selected: selected, separated: !selected) {
            PictureMark(image: item.picture, path: item.glyph, side: Tokens.Size.pictureRow, inverted: selected)
                .padding(.vertical, CGFloat(Tokens.Spacing.step4))
        } title: {
            Text(verbatim: item.title(appearance))
                .designText(tone.primary, size: Tokens.TextSize.body, weight: .medium)
                .lineLimit(1)
                .truncationMode(.tail)
        } meta: {
            Text(verbatim: item.countText(appearance))
                .designText(item.isBelowMinimum && !selected ? \.signal : tone.tertiary, size: Tokens.TextSize.small)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        } lines: {
            Text(verbatim: item.placeLine)
                .designText(tone.secondary, size: Tokens.TextSize.small)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(height: Raster.line, alignment: .leading)
        } actions: {
            RowActions {
                RowAction(help: appearance.string("stash.item.open"), glyph: .expand) { choose(open: true) }
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)))
        .onTapGesture { choose(open: false) }
        .simultaneousGesture(TapGesture(count: 2).onEnded { choose(open: true) })
        .itemDraggable(item)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { choose(open: false) }
    }

    private func choose(open: Bool) {
        app.select(item.position)
        app.reveal(open)
    }
}
