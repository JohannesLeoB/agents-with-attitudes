import Foundation

struct ComponentEstimateEngine: Sendable {
    /// Markers the price corpus writes on anchors priced per component, per running metre or per square metre.
    static let atom = "component_price_atom"
    static let perRunningMetre = "per_lfm"
    static let perSquareMetre = "per_m2"

    let cost: CostModel
    let pricing: EstimatePack.Pricing

    func selectCandidates(for requirement: ComponentRequirement, anchors: [CandidateReleaseDecision]) -> [CandidateReleaseDecision] {
        anchors
            .filter { !$0.isSuperseded && ($0.isReleaseReady || $0.sourceKind == .ruleBasedAnchor) }
            .filter { !requirement.forbiddenComponentClasses.contains($0.componentClass) }
            .filter { requirement.allowedComponentClasses.contains($0.componentClass) }
            .filter { anchor in
                if anchor.componentClass == .alternative { return false }
                let carryforwardStatus = anchor.carryforwardRuleStatus.lowercased()
                let carryforwardSafe = carryforwardStatus.hasPrefix("double_ep_gp") || carryforwardStatus.contains("double_e_g_price")
                if CarryforwardRule.isForbiddenContext(anchor.evidenceQuote, words: pricing.sumWords) && !carryforwardSafe {
                    return false
                }
                if !densityCompatible(anchor: anchor, requirement: requirement) { return false }
                return scopeCompatible(anchor: anchor, requirement: requirement)
            }
            .map { anchor in (anchor: anchor, score: score(anchor: anchor, requirement: requirement)) }
            .filter { $0.score > 0 }
            .sorted { lhs, rhs in
                if lhs.score == rhs.score { return lhs.anchor.decisionScore > rhs.anchor.decisionScore }
                return lhs.score > rhs.score
            }
            .map(\.anchor)
    }

    private func densityCompatible(anchor: CandidateReleaseDecision, requirement: ComponentRequirement) -> Bool {
        let component = requirement.component
        guard component.componentClass == .kitchenRun || component.componentClass == .aggregateKitchen else { return true }
        let queryDensity = EquipmentDensity.classifyQuery(
            drawerCount: component.drawerCount,
            lengthM: component.unit == .runningMetre ? component.quantity : component.widthM,
            bands: pricing.densityBands
        )
        guard queryDensity != .unknown else { return true }
        return !queryDensity.isHardIncompatible(with: anchor.equipmentDensity)
    }

    private func mentions(_ text: String, _ words: [String]) -> Bool {
        words.contains { text.contains($0) }
    }

    private func scopeCompatible(anchor: CandidateReleaseDecision, requirement: ComponentRequirement) -> Bool {
        let rules = pricing
        if requirement.component.type == .drawerAddon {
            let lower = [anchor.candidateID, anchor.component, anchor.title].joined(separator: " ").lowercased()
            if mentions(lower, rules.addonRejectWords) { return false }
            return anchor.sourceKind == .ruleBasedAnchor && mentions(lower, rules.addonAnchorWords)
        }
        if requirement.component.componentClass == .baseUnit {
            let lower = [anchor.component, anchor.title, anchor.evidenceQuote].joined(separator: " ").lowercased()
            if requirement.component.unit == .piece {
                if anchor.sourceKind != .ruleBasedAnchor && anchor.ruleNotes != Self.atom { return false }
                if anchor.ruleNotes == Self.atom, let cap = rules.singleUnitAtomMax, anchor.priceNetGuess > cap { return false }
            }
            if requirement.component.type != .drawerAddon && mentions(lower, rules.addonWords) {
                return false
            }
            if mentions(lower, rules.largeUnitWords) {
                return anchor.sourceKind == .ruleBasedAnchor && !rules.ruleAnchorPrefix.isEmpty && anchor.candidateID.hasPrefix(rules.ruleAnchorPrefix)
            }
        }
        if requirement.component.componentClass == .worktopSurface,
           requirement.component.unit == .squareMetre,
           anchor.ruleNotes != Self.atom {
            return false
        }
        if requirement.component.componentClass == .logistics, let cap = rules.logisticsMax, anchor.priceNetGuess > cap {
            return false
        }
        return true
    }

    private func score(anchor: CandidateReleaseDecision, requirement: ComponentRequirement) -> Double {
        let component = requirement.component
        let weights = pricing.weights
        var score = anchor.decisionScore + anchor.confidence
        let lower = [anchor.component, anchor.title, anchor.evidenceQuote, anchor.ruleNotes].joined(separator: " ").lowercased()
        if anchor.ruleNotes == Self.atom { score += weights.atom }
        if anchor.sourceKind == .ruleBasedAnchor { score += weights.rule }
        for material in component.materials where lower.contains(material.lowercased()) {
            score += weights.material
        }
        if component.type == .drawerAddon {
            if mentions(lower, pricing.addonWords) { score += weights.addon }
            for rule in pricing.materials where component.materials.contains(rule.material) && lower.contains(rule.material) {
                score += rule.addonBonus ?? 0
            }
        }
        if component.componentClass == .baseUnit && mentions(lower, pricing.singleUnitWords) { score += weights.singleUnit }
        if component.componentClass == .kitchenRun {
            for word in pricing.runWords where lower.contains(word.word) { score += word.bonus }
        }

        if component.componentClass == .kitchenRun || component.componentClass == .aggregateKitchen {
            let queryDensity = EquipmentDensity.classifyQuery(
                drawerCount: component.drawerCount,
                lengthM: component.unit == .runningMetre ? component.quantity : component.widthM,
                bands: pricing.densityBands
            )
            if let queryLevel = queryDensity.level, let anchorLevel = anchor.equipmentDensity.level {
                if queryLevel == anchorLevel { score += weights.densitySame } else if abs(queryLevel - anchorLevel) == 1 { score += weights.densityNear }
            }
        }
        for rule in pricing.materials where component.materials.contains(rule.material) && lower.contains(rule.material) {
            score += rule.bonus
        }
        if mentions(lower, pricing.alternativeWords) { score += weights.alternative }
        return score
    }

    func price(requirement: ComponentRequirement, candidates: [CandidateReleaseDecision]) -> Decimal {
        guard !candidates.isEmpty else { return 0 }
        if requirement.component.type == .drawerAddon {
            let additive = candidates
                .filter { $0.sourceKind == .ruleBasedAnchor }
                .map { adjustedPrice(candidate: $0, requirement: requirement) }
                .reduce(Decimal(0), +)
            if additive > 0 { return additive }
        }
        let weights = pricing.weights
        let weighted = candidates.reduce((sum: Decimal(0), weights: Decimal(0))) { partial, candidate in
            let unitAdjusted = adjustedPrice(candidate: candidate, requirement: requirement)
            let weight = Decimal(max(weights.minWeight, candidate.decisionScore + (candidate.sourceKind == .ruleBasedAnchor ? weights.ruleWeight : 0)))
            return (partial.sum + unitAdjusted * weight, partial.weights + weight)
        }
        return weighted.weights == 0 ? 0 : weighted.sum / weighted.weights
    }

    private func adjustedPrice(candidate: CandidateReleaseDecision, requirement: ComponentRequirement) -> Decimal {
        let component = requirement.component
        let base = candidate.ruleSafePriceNet ?? candidate.priceNetGuess

        if candidate.sourceKind == .ruleBasedAnchor {
            guard let rule = pricing.ruleAnchors.first(where: { $0.id == candidate.candidateID }) else {
                return base * (component.unit == .piece ? Decimal(component.quantity) : Decimal(1))
            }
            guard component.materials.contains(rule.material) else { return 0 }
            if rule.byArea {
                let area = Decimal((component.widthM ?? component.quantity) * (component.depthM ?? 1.0))
                return base * max(Decimal(1), area)
            }
            return base * Decimal(component.quantity)
        }

        var price = base
        if candidate.ruleNotes == Self.atom {
            let lower = [candidate.component, candidate.title, candidate.evidenceQuote].joined(separator: " ").lowercased()
            if lower.contains(Self.perRunningMetre) {
                let length = component.unit == .piece ? (component.widthM ?? cost.cabinetWidthM) : component.quantity
                let scaled = base * Decimal(length)
                if component.componentClass == .baseUnit && component.unit == .piece {
                    return max(scaled, pricing.singleUnitMin)
                }
                return scaled
            }
            if lower.contains(Self.perSquareMetre) {
                var adjusted = base * Decimal(component.quantity)
                for area in pricing.areaFactors where !component.materials.isDisjoint(with: area.materials) {
                    adjusted *= Decimal(written: area.factor)
                }
                return adjusted
            }
            return base * (component.unit == .piece ? Decimal(component.quantity) : Decimal(1))
        }
        if let sourceLength = candidate.lengthM, sourceLength > 0, component.quantity > 0, component.unit == .runningMetre {
            let ratio = min(requirement.maxScaleFactor, max(pricing.weights.minScale, component.quantity / sourceLength))
            price *= Decimal(ratio)
        }
        let named = candidate.materialsText.lowercased()
        for rule in pricing.materials where component.materials.contains(rule.material) && !named.contains(rule.material) {
            price *= Decimal(written: rule.missingFactor)
        }
        return price
    }

    func spreadFactor(for requirement: ComponentRequirement, evidenceCount: Int, candidates: [CandidateReleaseDecision]) -> Decimal {
        let spread = pricing.spread
        if requirement.component.sizeQuality != .measured { return Decimal(written: spread.unmeasured) }

        if requirement.component.type != .drawerAddon {
            let unit = candidates
                .map { adjustedPrice(candidate: $0, requirement: requirement) }
                .filter { $0 > 0 }
                .map(\.double)
                .sorted()
            if unit.count >= 2 {
                let median = unit[unit.count / 2]
                if median > 0 {
                    let relHalfWidth = (unit.last! - unit.first!) / (2 * median)
                    let floor = requirement.component.componentClass == .baseUnit ? spread.floorSingleUnit : spread.floor
                    return Decimal(min(spread.max, max(floor, relHalfWidth)))
                }
            }
        }

        if requirement.component.componentClass == .baseUnit { return Decimal(written: spread.singleUnit) }
        if evidenceCount >= spread.manyFrom { return Decimal(written: spread.many) }
        if evidenceCount >= spread.fewFrom { return Decimal(written: spread.few) }
        return Decimal(written: spread.one)
    }

    func rationale(for requirement: ComponentRequirement, evidenceCount: Int) -> EstimateNote {
        let allowed = requirement.allowedComponentClasses.map(\.rawValue).sorted().joined(separator: ", ")
        let forbidden = requirement.forbiddenComponentClasses.map(\.rawValue).sorted().joined(separator: ", ")
        return EstimateNote("estimate.rationale", [allowed, forbidden, String(evidenceCount)])
    }

    func evidenceCase(from anchor: CandidateReleaseDecision) -> EvidenceCase {
        let unitPrice: Decimal?
        if let length = anchor.lengthM, length > 0 {
            unitPrice = anchor.priceNetGuess / Decimal(length)
        } else {
            unitPrice = anchor.sourceKind == .ruleBasedAnchor ? anchor.priceNetGuess : nil
        }
        return EvidenceCase(
            priceAnchorID: anchor.candidateID,
            sourceFile: anchor.sourceFile,
            page: anchor.page,
            project: anchor.project,
            component: anchor.component,
            scope: "\(anchor.componentClass.rawValue) · \(anchor.sourceKind.rawValue)",
            confidence: anchor.confidence,
            netPrice: anchor.ruleSafePriceNet ?? anchor.priceNetGuess,
            unitPrice: unitPrice,
            quote: anchor.evidenceQuote,
            risksExcluded: [EstimateNote("estimate.risk.noSums")]
        )
    }
}
