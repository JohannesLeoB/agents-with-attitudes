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
                SectionHead(text: Text(verbatim: group), detail: Text(verbatim: Format.number(members.count)))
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

/// Layers of the open editor as the first block of the right lane, as in a layout program's layer panel.
struct LayerBlock: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        let layers = draws.editor.layers
        if !layers.isEmpty {
            BlockHead(key: "draws.layers")
            ForEach(Array(layers.enumerated()), id: \.element.id) { index, layer in
                FieldRow(label: Text(verbatim: appearance.string(layer.key)), line: index < layers.count - 1) {
                    ToggleSwitch(isOn: Binding(get: { !draws.isHidden(layer) }, set: { _ in draws.toggle(layer) }), labelKey: layer.key)
                }
            }
        }
    }
}
