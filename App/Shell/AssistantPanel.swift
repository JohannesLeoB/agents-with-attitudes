import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantPanel: View {
    let session: AppSession
    @Environment(\.appearance) private var appearance
    @State private var whole = CGFloat.zero
    @State private var thread = CGFloat.zero

    private var desk: DeskState { session.desk }

    var body: some View {
        let turns = session.chat.turns
        let room = CGFloat(desk.blob.panelRoom(window: desk.window, measure: desk.measure)) - (whole - thread)
        VStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Rectangle()
                .fill(appearance.color(\.inverseLine))
                .frame(height: CGFloat(Tokens.Size.hairline))
                .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
            if !turns.isEmpty {
                AssistantThread(turns: turns, room: room, retry: session.retryAssistant, decide: session.decideStock, settle: session.settleProposal,
                                ask: session.askProposal)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { thread = $0 }
                    .onDisappear { thread = 0 }
            }
            if !session.assistantOff && session.assistantConnectionKey == nil && turns.isEmpty {
                appearance.text(session.assistantHintKey)
                    .foregroundStyle(appearance.color(\.onInverseTertiary))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            AssistantComposer(session: session, close: desk.close)
        }
        .typeStyle(Tokens.TextStyle.body)
        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
        .padding(.bottom, CGFloat(Tokens.Spacing.step8))
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { whole = $0 }
        .assistantDrop(session)
        .onAppear { session.seeAssistant() }
    }
}
