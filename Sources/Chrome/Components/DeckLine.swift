import Design
import SwiftUI

public struct DeckLine<Mark: View, Label: View>: View {
    var trailing: CGFloat
    let mark: Mark
    let label: Label

    public init(trailing: CGFloat = Deck.toggleRoom, @ViewBuilder mark: () -> Mark, @ViewBuilder label: () -> Label) {
        self.trailing = trailing
        self.mark = mark()
        self.label = label()
    }

    public var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            mark.padding(.trailing, CGFloat(Tokens.Spacing.step12))
            label
        }
        .padding(.leading, Deck.inset)
        .padding(.trailing, trailing)
        .frame(height: Deck.row)
    }
}
