import Chrome
import Design
import Draws
import SwiftUI

/// Layers of the open editor as the first block of the right lane, as in a layout program's layer panel:
/// a dot in the layer's ink, its name, and an eye to show or hide it.
struct LayerBlock: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        let layers = draws.editor.layers
        if !layers.isEmpty {
            BlockHead(key: "draws.layers")
            ForEach(Array(layers.enumerated()), id: \.element.id) { index, layer in
                let hidden = draws.isHidden(layer)
                let dot = Text(verbatim: "●").foregroundStyle(DrawsIcon.tone(layer.tone, appearance))
                FieldRow(label: Text("\(dot) \(appearance.string(layer.key))"), line: index < layers.count - 1) {
                    SymbolButton(help: appearance.string(layer.key), glyph: hidden ? .eyeOff : .eye, ringed: false) { draws.toggle(layer) }
                        .accessibilityValue(appearance.text(hidden ? "draws.layer.hidden" : "draws.layer.shown"))
                }
                .opacity(hidden ? Tokens.Opacity.settled : 1)
            }
        }
    }
}
