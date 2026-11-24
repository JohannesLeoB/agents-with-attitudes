import Foundation

/// The pack's hand-kept anchors as price evidence.
public struct SeedAnchors: PriceAnchorPort {
    let seed: EstimatePack.Seed

    public init(_ pack: EstimatePack) {
        seed = pack.seed
    }

    public func activeAnchors() throws -> [CandidateReleaseDecision] {
        seed.anchors.compactMap { anchor in
            ComponentClass(rawValue: anchor.componentClass).map { anchorDecision(anchor, componentClass: $0) }
        }
    }

    static let sourceFile = "RULE_BASED_SEED"

    private func anchorDecision(_ anchor: EstimatePack.Seed.Anchor, componentClass: ComponentClass) -> CandidateReleaseDecision {
        CandidateReleaseDecision(
            candidateID: anchor.id,
            sourceFile: Self.sourceFile,
            page: 0,
            project: seed.project,
            component: anchor.component,
            trade: seed.trade,
            priceNetGuess: anchor.price,
            confidence: seed.confidence,
            duplicateCount: 1,
            currentStatus: "active",
            proposedStatus: "release_rule_based",
            supersededBy: nil,
            decisionScore: seed.confidence,
            decisionReason: seed.reason,
            helpNeeded: "",
            title: anchor.title,
            evidenceQuote: anchor.quote,
            carryforwardRuleStatus: "not_applicable",
            ruleSafePriceNet: anchor.price,
            ruleNotes: seed.notes,
            componentClass: componentClass,
            sourceKind: .ruleBasedAnchor
        )
    }
}
