import Chrome
import Design
import Shell
import Stash
import SwiftUI

struct ItemList: View {
    let items: [Item]
    @Environment(StashState.self) private var app
    @State private var window = Tokens.Count.listWindow

    var body: some View {
        let order = items.map(\.position)
        RowsOrTiles(items: items, layout: .rows,
                    window: RowsWindow(shown: window, rowEstimate: Tokens.Size.itemRowEstimate, tileEstimate: Tokens.Size.mediaTileEstimate) {
                        window += Tokens.Count.listWindowStep
                    }) { item in
            ItemRow(item: item, order: order)
        } tile: { item in
            ItemRow(item: item, order: order)
        }
        .onChange(of: app.selectedPosition) { _, _ in keepSelectionInWindow() }
    }

    private func keepSelectionInWindow() {
        guard let at = items.firstIndex(where: { $0.position == app.selectedPosition }), at >= window else { return }
        window = at + Tokens.Count.listWindowStep
    }
}
