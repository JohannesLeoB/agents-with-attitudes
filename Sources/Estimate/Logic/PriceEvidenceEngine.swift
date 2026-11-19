import Core
import Foundation

struct PriceEvidenceEngine: Sendable {
    private let resolver = ComponentResolveEngine()
    private let components = ComponentEstimateEngine()

    func estimate(_ request: EstimateInput, anchors: [CandidateReleaseDecision], factors: [ActiveFactor]) -> EstimateResult {
        let requirements = resolver.resolve(request)
        var lines: [EstimateLine] = []
        var allEvidence: [EvidenceCase] = []
        var dataGaps: [Notice] = []

        var missingComponents = 0

        for requirement in requirements {
            let candidates = components.selectCandidates(for: requirement, anchors: anchors)
            if candidates.count < requirement.minEvidenceCount {
                dataGaps.append(Notice("estimate.gap.evidenceShort", [String(candidates.count), String(requirement.minEvidenceCount), requirement.component.type.localizationKey]))
            }
            guard !candidates.isEmpty else { missingComponents += 1; continue }

            let chosen = Array(candidates.prefix(5))
            let evidence = chosen.map { components.evidenceCase(from: $0) }
            let expected = components.price(requirement: requirement, candidates: chosen)
            let spread = components.spreadFactor(for: requirement, evidenceCount: chosen.count, candidates: chosen)
            let range = PriceRange(
                low: expected * (Decimal(1) - spread),
                expected: expected,
                high: expected * (Decimal(1) + spread),
                currency: "EUR"
            )
            lines.append(EstimateLine(
                id: UUID(),
                component: requirement.component,
                priceRange: range,
                evidence: evidence,
                rationale: components.rationale(for: requirement, evidenceCount: evidence.count)
            ))
            allEvidence.append(contentsOf: evidence)
        }

        let stochasticComponents: [StochasticEngine.Component] = lines.map { line in
            let expectedD = line.priceRange.expected.double
            let highD = line.priceRange.high.double
            let spread = expectedD > 0 ? max(0, (highD - expectedD) / expectedD) : 0
            return .init(median: expectedD, sigma: StochasticEngine.sigma(fromRelativeSpread: spread))
        }
        let aggregate = StochasticEngine.aggregate(components: stochasticComponents)
        let expected = Decimal(aggregate.mean.rounded())
        let baseTotal = PriceRange(
            low: Decimal(aggregate.low.rounded()),
            expected: expected,
            high: Decimal(aggregate.high.rounded()),
            currency: "EUR"
        )
        let implausible = requirements.filter { $0.component.scopeNotes.contains(.sizeImplausible) }
        for requirement in implausible {
            dataGaps.append(Notice("estimate.gap.sizeImplausible", [requirement.component.type.localizationKey]))
        }

        let evidenceConfidence = allEvidence.isEmpty ? 0.2 : allEvidence.map(\.confidence).reduce(0, +) / Double(allEvidence.count)
        let evidenceScore = max(0.1, min(0.95, evidenceConfidence - Double(dataGaps.count) * 0.04))
        var confidence = StochasticEngine.confidence(evidenceScore: evidenceScore, relativeWidth: aggregate.relativeWidth)

        if !implausible.isEmpty { confidence = min(confidence, 0.35) }

        if missingComponents > 0 {
            confidence = max(0.1, confidence * pow(0.6, Double(missingComponents)))
            dataGaps.append(Notice("estimate.gap.missingComponents", [String(missingComponents)]))
        }
        let baseLaborValue = expected * Decimal(string: "0.42")!
        let excluded = [
            Notice("estimate.excluded.atomic"),
            Notice("estimate.excluded.carryover"),
            Notice("estimate.excluded.netTotal"),
            Notice("estimate.excluded.vat"),
            Notice("estimate.excluded.alternative"),
        ]
        let scopeNotes = request.scope.notes.isEmpty ? [Notice("estimate.scope.default")] : request.scope.notes
        let calibration = applyActiveFactors(baseTotal: baseTotal, lines: lines, factors: factors)
        let laborValue = calibration.total.expected * Decimal(string: "0.42")!

        let bottomUp = BottomUpCostEngine().estimate(components: requirements.map(\.component))
        if bottomUp.total > 0 {
            let floorEUR = bottomUp.total.double
            let ratio = calibration.total.expected.double / floorEUR
            if ratio < 0.95 {
                dataGaps.append(Notice("estimate.gap.belowFloor", [String(Int(floorEUR.rounded()))]))
            }
        }

        return EstimateResult(
            request: request,
            lines: lines,
            totalRange: calibration.total,
            laborValue: laborValue,
            confidence: confidence,
            evidence: Array(allEvidence.prefix(12)),
            dataGaps: dataGaps,
            excludedRisks: excluded,
            scopeNotes: scopeNotes,
            baseTotalRange: baseTotal,
            baseLaborValue: baseLaborValue,
            calibrationApplications: calibration.applications,
            bottomUpCost: bottomUp
        )
    }

    private func applyActiveFactors(baseTotal: PriceRange, lines: [EstimateLine], factors all: [ActiveFactor]) -> (total: PriceRange, applications: [AppliedFactor]) {
        let factors = all.filter { $0.status == .active }
        guard !factors.isEmpty, baseTotal.expected > 0 else { return (baseTotal, []) }

        var finalExpected = baseTotal.expected
        var applications: [AppliedFactor] = []
        for factor in factors {
            let basis: Decimal
            if factor.target == .wholeEstimate {
                basis = baseTotal.expected
            } else {
                basis = lines
                    .filter { factor.target.matches(component: $0.component) }
                    .map(\.priceRange.expected)
                    .reduce(Decimal(0), +)
            }
            guard basis > 0 else { continue }
            let delta = basis * (factor.multiplier - Decimal(1))
            finalExpected += delta
            applications.append(AppliedFactor(
                factorID: factor.id,
                reason: factor.reason,
                target: factor.target,
                multiplier: factor.multiplier,
                appliedDeltaNet: delta
            ))
        }
        guard finalExpected > 0 else { return (baseTotal, applications) }
        let ratio = finalExpected / baseTotal.expected
        return (
            PriceRange(
                low: baseTotal.low * ratio,
                expected: finalExpected,
                high: baseTotal.high * ratio,
                currency: baseTotal.currency
            ),
            applications
        )
    }
}

public struct SeedAnchors: PriceAnchorPort {
    public init() {}

    public func activeAnchors() throws -> [CandidateReleaseDecision] {
        Self.all()
    }

    static func all() -> [CandidateReleaseDecision] {
        [
            baseline(
                id: "BASE_UC_060_DOOR_SHELF",
                component: "60cm Unterschrank Tür/Fachboden",
                price: 820,
                title: "Konservativer Baseline-Anker für 60cm Unterschrank mit Tür und Fachboden.",
                quote: "Manuell gepflegter Seed-Regelanker; nur für atomare Unterschrank-Anfragen, nicht aus PDF-Angebot.",
                componentClass: .baseUnit
            ),
            baseline(
                id: "BASE_UC_060_DRAWERS_SIMPLE",
                component: "60cm Unterschrank einfache Schübe",
                price: 1250,
                title: "Konservativer Baseline-Anker für 60cm Unterschrank mit einfachen Schubkästen.",
                quote: "Manuell gepflegter Seed-Regelanker; verhindert Skalierung von Küchenaggregaten auf Einzelmöbel.",
                componentClass: .baseUnit
            ),
            baseline(
                id: "BASE_DRAWER_LEGRABOX",
                component: "Legrabox Schubkasten",
                price: 180,
                title: "Legrabox-Schubkasten als atomarer Beschlagsanker.",
                quote: "Manuell gepflegter Seed-Regelanker je Schubkasten.",
                componentClass: .baseUnit
            ),
            baseline(
                id: "BASE_DRAWER_OAK_UPCHARGE",
                component: "Eichenschubkasten Aufpreis",
                price: 140,
                title: "Eiche-Aufpreis pro Schubkasten.",
                quote: "Manuell gepflegter Seed-Regelanker je Eichenschubkasten.",
                componentClass: .baseUnit
            ),
            baseline(
                id: "BASE_LINOL_FRONT_PER_LFM",
                component: "Linoleumfront pro Laufmeter",
                price: 680,
                title: "Linoleumfronten als konservativer Laufmeter-Aufpreis.",
                quote: "Manuell gepflegter Seed-Regelanker je Laufmeter Front.",
                componentClass: .kitchenRun
            ),
            baseline(
                id: "BASE_STAINLESS_FRONT_PER_M2",
                component: "Edelstahlfront pro Quadratmeter",
                price: 950,
                title: "Edelstahlfronten als konservativer Quadratmeter-Aufpreis.",
                quote: "Manuell gepflegter Seed-Regelanker je Quadratmeter Edelstahlfront.",
                componentClass: .island
            ),
        ]
    }

    private static func baseline(id: String, component: String, price: Decimal, title: String, quote: String, componentClass: ComponentClass) -> CandidateReleaseDecision {
        CandidateReleaseDecision(
            candidateID: id,
            sourceFile: "RULE_BASED_SEED",
            page: 0,
            supplier: "estimate.seed.supplier",
            project: "Baseline",
            component: component,
            trade: "Seed-Regel",
            priceNetGuess: price,
            confidence: 0.62,
            duplicateCount: 1,
            currentStatus: "active",
            proposedStatus: "release_rule_based",
            supersededBy: nil,
            decisionScore: 0.62,
            decisionReason: "Konservativer Baseline-Atom, weil PDF-Korpus keinen ausreichend sauberen atomaren Anker liefert.",
            helpNeeded: "",
            title: title,
            evidenceQuote: quote,
            carryforwardRuleStatus: "not_applicable",
            ruleSafePriceNet: price,
            ruleNotes: "rule_based_anchor; no_delete_policy; nicht aus PDF-Angebot.",
            componentClass: componentClass,
            sourceKind: .ruleBasedAnchor
        )
    }
}
