import Foundation
import Synchronization

public final class AnchorStore: PriceAnchorPort {
    private let source: any AnchorRowsPort
    private let fallback: any PriceAnchorPort
    private let scopeDensity: ScopeDensityEngine
    private let classes: [EstimatePack.Pricing.AnchorClass]
    private let cache = Mutex<[CandidateReleaseDecision]>([])

    public init(source: any AnchorRowsPort, scopeSignaturesURL: URL? = nil, fallback: any PriceAnchorPort, pack: EstimatePack = .empty) {
        self.source = source
        classes = pack.pricing.anchorClasses
        self.fallback = fallback
        self.scopeDensity = Self.loadScopeDensity(from: scopeSignaturesURL)
    }

    @discardableResult
    public func warmUp() async throws -> Int {
        let rows = try await source.fetchAnchorRows()
        let anchors = rows.compactMap { Self.anchor(from: $0, classes: classes) }
        guard anchors.isEmpty == false else { return 0 }
        cache.withLock { $0 = anchors }
        return anchors.count
    }

    public func activeAnchors() throws -> [CandidateReleaseDecision] {
        let cached = cache.withLock { $0 }
        guard cached.isEmpty == false else {
            return try fallback.activeAnchors()
        }
        let known = Set(cached.map(\.candidateID))
        let rules = try fallback.activeAnchors().filter { $0.sourceKind == .ruleBasedAnchor && !known.contains($0.candidateID) }
        return scopeDensity.enrich(cached) + rules
    }

    private static func loadScopeDensity(from url: URL?) -> ScopeDensityEngine {
        guard let url, let raw = try? String(contentsOf: url, encoding: .utf8) else {
            return ScopeDensityEngine(densityByCandidate: [:])
        }
        return ScopeDensityEngine(csv: raw)
    }

    private static func anchor(from row: [String: String], classes: [EstimatePack.Pricing.AnchorClass]) -> CandidateReleaseDecision? {
        let id = row.string("candidate_id")
        guard id.isEmpty == false else { return nil }
        let price = row.decimal("price_net")
        guard price > 0 else { return nil }
        if row.string("superseded_by_candidate").isEmpty == false { return nil }

        let materials = row.string("materials")
        let dimension = row.string("dimension_raw")
        let original = row.string("original_text")
        let classRaw = row.string("component_class")
        let component = [materials, dimension].filter { !$0.isEmpty }.joined(separator: " ")

        let label = [classRaw, materials, dimension]
            .filter { $0.isEmpty == false }.joined(separator: " ")
        let status = row.string("status").isEmpty ? "release_candidate" : row.string("status")
        let title = label.isEmpty ? id : label
        let quote = original.isEmpty ? label : original
        let componentClass = ComponentClass(rawValue: classRaw)
            ?? CandidateReleaseDecision.classify([component, row.string("doc_type"), title, quote, status], by: classes)

        return CandidateReleaseDecision(
            candidateID: id,
            sourceFile: row.string("document"),
            page: row.int("page_start"),
            project: row.string("project"),
            component: component,
            trade: row.string("doc_type"),
            priceNetGuess: price,
            confidence: row.double("confidence"),
            duplicateCount: 0,
            currentStatus: status,
            proposedStatus: status,
            supersededBy: nil,
            decisionScore: row.double("confidence"),
            decisionReason: row.string("risk_flags"),
            helpNeeded: "",
            title: title,
            evidenceQuote: quote,
            carryforwardRuleStatus: "",
            ruleSafePriceNet: nil,
            ruleNotes: row.string("scope_json"),
            componentClass: componentClass,
            sourceKind: .pdfOffer
        )
    }
}
