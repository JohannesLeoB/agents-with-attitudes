import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantPanel: View {
    let session: AppSession
    @Environment(\.appearance) private var appearance
    @State private var composer = CGFloat.zero

    private var desk: DeskState { session.desk }

    var body: some View {
        let turns = session.chat.turns
        let gap = CGFloat(Tokens.Spacing.step8)
        let room = CGFloat(desk.blob.panelRoom(window: desk.window, measure: desk.measure)) - composer - CGFloat(Tokens.Size.hairline) - gap * 3
        VStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Hairline(tone: \.inverseLine)
                .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
            if !turns.isEmpty {
                AssistantThread(turns: turns, room: room, retry: session.retryAssistant, decide: session.decideStock, settle: session.settleProposal,
                                ask: session.askProposal)
            }
            if !session.assistantOff && session.assistantConnectionKey == nil && turns.isEmpty {
                appearance.text(session.assistantHintKey)
                    .foregroundStyle(appearance.color(\.onInverseTertiary))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            AssistantComposer(session: session, close: desk.close)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { composer = $0 }
        }
        .typeStyle(Tokens.TextStyle.body)
        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
        .padding(.bottom, CGFloat(Tokens.Spacing.step8))
        .assistantDrop(session)
        .onAppear { session.seeAssistant() }
    }
}
