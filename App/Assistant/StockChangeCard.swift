import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct StockChangeCard: View {
    @Environment(\.appearance) private var appearance
    let change: StockChange
    let decide: (StockChange, ProposalDecision) -> Void

    var body: some View {
        DecisionCard(kindKey: "shell.assistantCard.kind.stock", title: change.title,
                     pending: change.sourceHost.map { appearance.format("shell.assistantCard.stockSource", $0) }, state: change.state,
                     outcome: change.outcome, decide: { decide(change, $0) }) {
            EmptyView()
        }
    }
}
