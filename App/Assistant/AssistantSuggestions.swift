import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantSuggestions: View {
    @Environment(\.assistantSurface) private var surface
    let suggestions: [String]
    let ask: (String) -> Void

    var body: some View {
        ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step6)) {
            ForEach(Array(suggestions.enumerated()), id: \.offset) { _, suggestion in
                SuggestionChip(label: suggestion, ink: surface.ink) { ask(suggestion) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
