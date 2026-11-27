import AppKit
import Assistant
import Chrome
import Design
import SwiftUI

struct ProposalCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let proposal: Proposal
    let settle: (Proposal, ProposalDecision) -> Void
    @State private var copied = false

    var body: some View {
        DecisionCard(kindKey: Self.kindKey(proposal.action), title: proposal.title,
                     pending: copied ? appearance.string("shell.assistantCard.copied") : proposal.detail, state: proposal.state,
                     outcome: proposal.outcome, confirmable: proposal.confirmable, revisable: shipping == nil,
                     decide: { settle(proposal, $0) }) {
            if case .formFill = proposal.action {
                TextButton(label: appearance.text("shell.assistantCard.view"), kind: surface.button) { settle(proposal, .open) }
            }
            if let shipping {
                TextButton(label: appearance.text("shell.assistantCard.shippingOpen"), kind: surface.primary, plate: surface.primaryPlate) {
                    settle(proposal, .open)
                }
                TextButton(label: appearance.text("shell.assistantCard.copyAddress"), kind: surface.button) { copy(shipping.address) }
            }
        }
    }

    private var shipping: ShippingLabel? {
        if case .shippingLabel(let label) = proposal.action { return label }
        return nil
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copied = true
    }

    static func kindKey(_ action: Proposal.Action) -> String {
        switch action {
        case .projectChange: "shell.assistantCard.kind.project"
        case .cartItem: "shell.assistantCard.kind.cart"
        case .timeEntry: "shell.assistantCard.kind.time"
        case .offerDraft: "shell.assistantCard.kind.offer"
        case .mailDraft: "shell.assistantCard.kind.mail"
        case .formFill: "shell.assistantCard.kind.form"
        case .shippingLabel: "shell.assistantCard.kind.shipping"
        case .contact: "shell.assistantCard.kind.contact"
        case .event: "shell.assistantCard.kind.appointment"
        case .taskChange: "shell.assistantCard.kind.task"
        }
    }
}
