import Chrome
import Design
import Draws
import SwiftUI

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
                FieldRow(label: appearance.text(layer.key), line: index < layers.count - 1) {
                    HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                        if ink == nil {
                            StatusDot(fill: DrawsIcon.tone(layer.tone, appearance))
                                .accessibilityHidden(true)
                        }
                        if ink != nil, let own = CompareInks.own(layer.tone, draws), own {
                            TextButton(label: appearance.text("draws.layer.ink.reset"), size: .compact, pressed: false) {
                                CompareInks.reset(layer.tone, draws)
                            }
                            .fixedSize()
                        }
                        if let ink {
                            ColorWell(color: ink, label: appearance.text("draws.layer.ink"))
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
