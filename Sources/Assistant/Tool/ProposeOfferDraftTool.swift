import Estimate
import Foundation

public struct ProposeOfferDraftTool: ToolPort {
    private let cards: any ConversationCardsPort
    private let text: any TextPort

    public init(cards: any ConversationCardsPort, text: any TextPort) {
        self.cards = cards
        self.text = text
    }

    public static let toolName = "propose_offer_draft"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .estimate }
    public var parameters: [ToolParameter] {
        [ToolParameter("customer", required: true), ToolParameter("title", required: true), ToolParameter("estimate_id")]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let customer = input.text("customer")
        let title = input.text("title")
        guard customer.isEmpty == false, title.isEmpty == false else { return .failure("assistant.offer.noCustomer") }
        guard let conversation = scope.conversation else { return .failure("assistant.offer.noEstimate") }
        let blocks = await cards.blocks(in: conversation)
        let wanted = input.optionalText("estimate_id")
        let estimates = blocks.compactMap { block -> (id: String, mid: Double)? in
            guard case .estimate(let id, _, _, _, let mid, _, _) = block else { return nil }
            return (id, mid)
        }
        guard let estimate = wanted.map({ id in estimates.last { $0.id == id } }) ?? estimates.last else {
            return .failure("assistant.offer.noEstimate")
        }
        let lines = blocks.compactMap { block -> [EstimateBreakdownLine]? in
            guard case .estimateBreakdown(let id, let lines, _) = block, id == estimate.id else { return nil }
            return lines
        }.last ?? []
        var positions = lines.compactMap { line -> OfferPosition? in
            guard line.kind != .open, let amount = line.amountNet else { return nil }
            return OfferPosition(label: text.text(line.label.key, line.label.arguments), amountNet: amount)
        }
        if positions.isEmpty { positions = [OfferPosition(label: title, amountNet: estimate.mid)] }
        let draft = OfferDraft(customer: customer, title: title, positions: positions)
        let total = ListingEngine.wholeNumber(draft.totalNet)
        let card = Proposal(action: .offerDraft(draft), title: "\(title) \u{00B7} \(customer)",
                            detail: text.count("assistant.offer.detail", positions.count, [total]))
        return ToolResult(.make("assistant.offer.waiting", title, customer, total), cards: [.proposal(card)])
    }
}
