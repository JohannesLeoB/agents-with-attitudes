import AppKit
import Chrome
import Core
import Design
import Hub
import Mail
import Shell
import Stash
import SwiftUI

struct SettingsCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    let id: String
    let depth: Int
    let disconnecting: Bool

    var body: some View {
        let face = SettingsFace(id: id, context: context, readings: context.readings, appearance: appearance)
        CardFace(depth: depth, lacquered: true, last: true, bring: { context.state.open(id) }) { ink in
            CardHeader(front: depth == 0, ink: ink, dot: face.bad ? AlertDot(backdrop: \.lane) : nil) {
                MarkFaceView(face: face.mark)
            } title: {
                Text(verbatim: face.title)
                    .designText(size: Tokens.TextSize.body, weight: .medium)
                    .lineLimit(1)
                    .truncationMode(face.titleTruncation)
                    .help(face.title)
            } meta: {
                ViewThatFits(in: .horizontal) {
                    Text(verbatim: face.meta)
                        .font(.face(Tokens.TextSize.small))
                        .foregroundStyle(ink)
                        .opacity(CardStackEngine.metaOpacity(depth: depth))
                        .lineLimit(1)
                        .fixedSize()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer(minLength: 0)
                }
            } trailing: {
                CardHeadButton(help: appearance.string("card.close"), glyph: .close, ink: ink, fills: false) { context.state.close() }
            }
        } content: {
            ScrollView {
                SettingsDetail(context: context, id: id, disconnecting: disconnecting)
                    .padding(.bottom, CGFloat(Tokens.Spacing.step8))
            }
            .scrollIndicators(.automatic)
        }
    }
}
