import Chrome
import Core
import Design
import Shell
import Stash
import SwiftUI

struct StackRow: View {
    let item: Item
    let selected: Bool
    @Environment(AppState.self) private var app
    @Environment(\.appearance) private var appearance

    var body: some View {
        LaneRow(path: StashGlyph.path(MainCategory.symbol(for: item.mainCategory)),
                label: Text(verbatim: item.name.isEmpty ? String(item.position) : item.name), selected: selected,
                count: item.countText(appearance),
                countTone: selected ? \.onInverseSecondary : item.isBelowMinimum ? \.signal : \.inkTertiary) {
            app.select(item.position)
            app.reveal(false)
        }
        .simultaneousGesture(TapGesture(count: 2).onEnded { app.reveal(true) })
        .itemDraggable(item)
    }
}
