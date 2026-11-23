import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

/// Plan symbols as a library in the left lane, grouped like the cabinet library; a click picks the symbol and its tool.
struct SymbolLibrary: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let query: String
    @State private var openGroup: String?

    var body: some View {
        let setup = draws.setup.sketch
        let words = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let found = words.isEmpty ? setup.symbols : setup.symbols.filter { $0.name.localizedStandardContains(words) || $0.group.localizedStandardContains(words) }
        let chosen = draws.tool == .symbol ? draws.symbol ?? setup.symbols.first?.id : nil
        if found.isEmpty {
            Text(verbatim: appearance.string(words.isEmpty ? "draws.library.empty" : "draws.library.none"))
                .designText(\.inkTertiary, Tokens.TextStyle.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Raster.rowInset)
        }
        ForEach(setup.groups, id: \.self) { group in
            let members = found.filter { $0.group == group }
            if !members.isEmpty {
                let open = !words.isEmpty || (openGroup ?? setup.groups.first) == group
                FoldSection(text: Text(verbatim: group), detail: Text(verbatim: Format.number(members.count)), open: open, toggle: {
                    withAnimation(appearance.ease(Tokens.Duration.expand)) { openGroup = open ? "" : group }
                }) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(Tokens.Size.symbolTileMinWidth)), spacing: Raster.listInset)],
                              spacing: Raster.listInset) {
                        ForEach(members) { symbol in
                            SymbolTile(path: IconPath(data: symbol.path), title: Text(verbatim: symbol.name), selected: symbol.id == chosen) {
                                draws.symbol = symbol.id
                                draws.tool = .symbol
                            }
                        }
                    }
                }
            }
        }
    }
}
