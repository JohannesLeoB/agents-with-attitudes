import Design
import Shell
import SwiftUI

public struct DeckMark: View {
    let mark: String
    let name: String
    let ink: Color
    var alert: Bool
    var named: Bool
    var trailing: CGFloat

    public init(mark: String, name: String, ink: Color, alert: Bool = false, named: Bool = true, trailing: CGFloat = Deck.toggleRoom) {
        self.mark = mark
        self.name = name
        self.ink = ink
        self.alert = alert
        self.named = named
        self.trailing = trailing
    }

    public var body: some View {
        let side = CGFloat(Tokens.Size.symbolSize)
        DeckLine(trailing: trailing) {
            Text(verbatim: mark)
                .typeStyle(Tokens.TextStyle.mark)
                .lineLimit(1)
                .frame(width: side, height: side)
                .ring(Circle(), ink.opacity(Tokens.Opacity.ringOnMark))
                .overlay(alignment: .topTrailing) { if alert { DeckAlert() } }
        } label: {
            Text(verbatim: name)
                .typeStyle(Tokens.TextStyle.bodyEmphasis)
                .lineLimit(1)
                .truncationMode(.tail)
                .opacity(named ? 1 : 0)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
