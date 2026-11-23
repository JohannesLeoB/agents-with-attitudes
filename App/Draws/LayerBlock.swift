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
            LaneSection(id: "draws.layers", title: appearance.string("draws.layers")) {
            ForEach(Array(layers.enumerated()), id: \.element.id) { index, layer in
                let hidden = draws.isHidden(layer)
                let ink = CompareInks.binding(layer.tone, draws)
                let dot = Text(verbatim: "●").foregroundStyle(DrawsIcon.tone(layer.tone, appearance))
                FieldRow(label: ink == nil ? Text("\(dot) \(appearance.string(layer.key))") : appearance.text(layer.key), line: index < layers.count - 1) {
                    HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                        if ink != nil, let own = CompareInks.own(layer.tone, draws), own {
                            TextButton(label: appearance.text("draws.layer.ink.reset"), size: .compact, pressed: false) {
                                CompareInks.reset(layer.tone, draws)
                            }
                            .fixedSize()
                        }
                        if let ink {
                            ColorPicker(selection: ink, supportsOpacity: false) { appearance.text("draws.layer.ink") }
                                .labelsHidden()
                                .help(appearance.text("draws.layer.ink"))
                        }
                        SymbolButton(help: appearance.string(layer.key), glyph: hidden ? .eyeOff : .eye, ringed: false) { draws.toggle(layer) }
                            .accessibilityValue(appearance.text(hidden ? "draws.layer.hidden" : "draws.layer.shown"))
                    }
                }
                .opacity(hidden ? Tokens.Opacity.settled : 1)
            }
            }
        }
    }
}
