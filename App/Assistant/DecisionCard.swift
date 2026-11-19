import AppKit
import Assistant
import Chrome
import Design
import SwiftUI

enum ProposalDecision {
    case confirm, revise(String), cancel, open
}

struct DecisionCard<Extra: View>: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let kindKey: String
    let title: String
    let pending: String?
    let state: ProposalState
    let outcome: String?
    var confirmable = true
    var revisable = true
    let decide: (ProposalDecision) -> Void
    @ViewBuilder let extra: () -> Extra

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            AssistantCard(kindKey: kindKey, title: title, line: line)
            if state == .pending {
                ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step8)) {
                    if confirmable {
                        TextButton(label: appearance.text("shell.assistantCard.confirm"), kind: surface.primary, plate: surface.primaryPlate) {
                            decide(.confirm)
                        }
                    }
                    extra()
                    if revisable {
                        TextButton(label: appearance.text("shell.assistantCard.revise"), kind: surface.button) {
                            decide(.revise(appearance.format("shell.assistantCard.reviseAsk", title)))
                        }
                    }
                    TextButton(label: appearance.text("shell.assistantCard.cancel"), kind: surface.button) { decide(.cancel) }
                }
            }
        }
    }

    private var line: String? {
        switch state {
        case .pending: pending
        case .done: appearance.format("shell.assistantCard.done", outcome ?? "")
        case .cancelled: appearance.string("shell.assistantCard.cancelled")
        case .failed: appearance.format("shell.assistantCard.failed", outcome ?? "")
        }
    }
}
