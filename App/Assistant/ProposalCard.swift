import AppKit
import Assistant
import Chrome
import Design
import SwiftUI

enum ProposalDecision {
    case confirm, revise, cancel, open
}

struct ProposalCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let proposal: Proposal
    let settle: (Proposal, ProposalDecision) -> Void
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            AssistantCard(kindKey: Self.kindKey(proposal.action), title: proposal.title, line: line)
            if proposal.state == .pending {
                ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step8)) {
                    if proposal.confirmable {
                        TextButton(label: appearance.text("shell.assistantCard.confirm"), kind: surface.primary, plate: surface.primaryPlate) {
                            settle(proposal, .confirm)
                        }
                    }
                    if case .formFill = proposal.action {
                        TextButton(label: appearance.text("shell.assistantCard.view"), kind: surface.button) { settle(proposal, .open) }
                    }
                    if case .shippingLabel(let label) = proposal.action {
                        TextButton(label: appearance.text("shell.assistantCard.shippingOpen"), kind: surface.primary, plate: surface.primaryPlate) {
                            settle(proposal, .open)
                        }
                        TextButton(label: appearance.text("shell.assistantCard.copyAddress"), kind: surface.button) { copy(label.address) }
                    } else {
                        TextButton(label: appearance.text("shell.assistantCard.revise"), kind: surface.button) { settle(proposal, .revise) }
                    }
                    TextButton(label: appearance.text("shell.assistantCard.cancel"), kind: surface.button) { settle(proposal, .cancel) }
                }
            }
        }
    }

    private var line: String? {
        switch proposal.state {
        case .pending: copied ? appearance.string("shell.assistantCard.copied") : proposal.detail
        case .done: appearance.format("shell.assistantCard.done", proposal.outcome ?? "")
        case .cancelled: appearance.string("shell.assistantCard.cancelled")
        case .failed: appearance.format("shell.assistantCard.failed", proposal.outcome ?? "")
        }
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
        }
    }
}
