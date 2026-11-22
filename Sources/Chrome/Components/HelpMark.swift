import Design
import Shell
import SwiftUI

/// A small question mark that shows a longer explanation in a popover, instead of the text standing in the lane.
public struct HelpMark: View {
    @Environment(\.appearance) private var appearance
    let text: Text
    @State private var open = false

    public init(_ text: Text) {
        self.text = text
    }

    public var body: some View {
        SymbolButton(help: appearance.string("chrome.help"), glyph: .question, side: Tokens.Size.chipHeight, ringed: false) { open.toggle() }
            .popover(isPresented: $open, arrowEdge: .bottom) {
                text
                    .typeStyle(Tokens.TextStyle.body)
                    .foregroundStyle(appearance.color(\.inkSecondary))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: CGFloat(Tokens.Size.helpWidth), alignment: .leading)
                    .padding(CGFloat(Tokens.Spacing.step16))
            }
    }
}
