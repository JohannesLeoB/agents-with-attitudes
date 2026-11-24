import Chrome
import Design
import Stash
import SwiftData
import SwiftUI

struct ItemPickList: View {
    @Environment(\.appearance) private var appearance
    let items: [Item]
    let excluded: Set<Int>
    @Binding var selected: Int?
    @State private var query = ""

    private var candidates: [Item] {
        let tokens = SearchEngine.splitTokens(query)
        return items.filter { !excluded.contains($0.position) && SearchEngine.matches($0, tokens: tokens) }
    }

    var body: some View {
        VStack(spacing: Raster.listInset) {
            InputField(text: $query, placeholder: appearance.text("stash.search.label"), labelKey: "stash.search.label")
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(candidates) { item in
                        LaneRow(path: item.glyph,
                                label: Text(verbatim: appearance.item(item.position, item.name)), selected: selected == item.position) {
                            selected = item.position
                        }
                    }
                }
            }
            .frame(minHeight: CGFloat(Tokens.Size.listMinHeight))
        }
        .padding(.horizontal, Raster.listInset)
    }
}
