import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantThread: View {
    let turns: [ConversationTurn]
    let room: CGFloat
    let retry: () -> Void
    let decide: (StockChange, ProposalDecision) -> Void
    let settle: (Proposal, ProposalDecision) -> Void
    let ask: (String) -> Void
    @State private var height = CGFloat.zero

    var body: some View {
        ScrollView(.vertical) {
            VStack(spacing: CGFloat(Tokens.Spacing.step12)) {
                ForEach(turns) { turn in
                    AssistantMessage(turn: turn, last: turn.id == turns.last?.id, retry: retry, decide: decide, settle: settle, ask: ask)
                }
            }
            .padding(.vertical, CGFloat(Tokens.Spacing.step4))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollIndicators(.never)
        .defaultScrollAnchor(.bottom)
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .frame(height: min(height, max(0, room)))
    }
}
