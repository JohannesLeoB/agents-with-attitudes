import Core
import Foundation
import Storage

public actor EstimateEngine: EstimatePort {
    static let cabinetConfidence = 0.65
    static let noProjectID = "no-project"
    static let assumedCabinetCount = 7

    private let anchors: any PriceAnchorPort
    private let learningStore: any LearningLedgerPort
    private let articlePrices: (any ArticlePricePort)?
    private let devicePrices: (any ArticlePricePort)?
    private let auditStore: (any AuditPort)?
    private let parameterPort: (any CabinetParameterPort)?
    private let workshopFactors: WorkshopFactors
    private let actorUserID: String
    private let pack: EstimatePack
    private let parser: EstimateRequestParser
    private let priceEvidence: PriceEvidenceEngine

    private var parametersCache: CabinetParameters?
    private var projectIDBySession: [String: String] = [:]
    private var shownBySession: [String: (shown: Decimal, base: Decimal)] = [:]

    init(
        anchors: any PriceAnchorPort,
        learningStore: any LearningLedgerPort,
        articlePrices: (any ArticlePricePort)? = nil,
        devicePrices: (any ArticlePricePort)? = nil,
        auditStore: (any AuditPort)? = nil,
        parameterPort: (any CabinetParameterPort)? = nil,
        workshopFactors: WorkshopFactors = WorkshopFactors(),
        actorUserID: String = "local-user",
        pack: EstimatePack = .empty
    ) {
        self.pack = pack
        parser = EstimateRequestParser(pack)
        priceEvidence = PriceEvidenceEngine(pack)
        self.anchors = anchors
        self.learningStore = learningStore
        self.articlePrices = articlePrices
        self.devicePrices = devicePrices
        self.auditStore = auditStore
        self.parameterPort = parameterPort
        self.workshopFactors = workshopFactors
        self.actorUserID = actorUserID
    }

    public func estimate(projectID: String?, text: String, override: EstimateOverride = EstimateOverride()) async throws -> CostEstimate {
        try await run(projectID: projectID, text: text, override: override, keep: true)
    }

    /// The same estimate without writing a session to the learning ledger, for a price that follows the drawing as it changes.
    public func preview(projectID: String?, text: String, override: EstimateOverride = EstimateOverride()) async throws -> CostEstimate {
        try await run(projectID: projectID, text: text, override: override, keep: false)
    }

    static let previewID = "preview"

    private func run(projectID: String?, text: String, override: EstimateOverride, keep: Bool) async throws -> CostEstimate {
        let request = parser.parse(text)
        if Self.isKitchen(request) || override.cabinetCount != nil {
            return try await estimateKitchen(request, projectID: projectID, override: override, keep: keep)
        }
        let activeAnchors = try anchors.activeAnchors()
        let result = priceEvidence.estimate(request, anchors: activeAnchors, factors: try learningStore.activeFactors())
        guard keep else { return Self.map(result, estimateID: Self.previewID, projectID: projectID ?? Self.noProjectID) }
        let session = try learningStore.saveSession(from: result)
        if let projectID { projectIDBySession[session.id] = projectID }
        shownBySession[session.id] = (result.totalRange.expected, result.baseTotalRange.expected)
        return Self.map(result, estimateID: session.id, projectID: projectID ?? Self.noProjectID)
    }

    static func isKitchen(_ request: EstimateInput) -> Bool {
        let text = request.rawText.lowercased()
        if text.contains("küche") || text.contains("kueche") || text.contains("kitchen") { return true }
        if request.components.contains(where: { [.kitchenRun, .island, .aggregateKitchen].contains($0.componentClass) }) { return true }
        let singleCabinets = request.components.filter { [.baseUnit, .tallCabinetBlock].contains($0.componentClass) }.count
        return singleCabinets >= 2
    }

    private func estimateKitchen(_ request: EstimateInput, projectID: String?, override: EstimateOverride, keep: Bool) async throws -> CostEstimate {
        let engine = CabinetEngine(params: await cabinetParameters(), pack: pack)
        var spec = engine.spec(components: request.components, scope: request.scope, distanceKm: override.distanceKm)
        var sizeHint: EstimateNote?

        if let count = override.cabinetCount, count > 0 { spec.cabinetCount = count }
        if let frontExecution = override.frontExecution {
            spec.frontExecution = FrontExecution.named(frontExecution, in: pack) ?? FrontExecution.infer(from: [frontExecution], in: pack)
        }
        if let legrabox = override.drawersLegrabox, legrabox >= 0 { spec.drawersLegrabox = legrabox }
        if let solid = override.drawersSolid, solid >= 0 { spec.drawersSolid = solid }
        if let workshop = override.workshop { spec.workshop = workshop }

        if spec.cabinetCount < 1 {
            spec.cabinetCount = Self.assumedCabinetCount
            sizeHint = EstimateNote("estimate.hint.sizeMissing")
        }
        let cabinet = engine.estimate(spec)

        let result = EstimateResult(
            request: request, lines: [], totalRange: cabinet.range, laborValue: cabinet.installationShare,
            confidence: Self.cabinetConfidence, evidence: [], dataGaps: [],
            excludedRisks: cabinet.excludes.map(\.detail), scopeNotes: cabinet.assumptions)
        guard keep else {
            return Self.mapCabinet(cabinet, estimateID: Self.previewID, projectID: projectID ?? Self.noProjectID,
                                   sizeHint: sizeHint, openFields: override.openFields)
        }
        let session = try learningStore.saveSession(from: result)

        try learningStore.saveCabinetSnapshot(sessionID: session.id, snapshot: cabinet.parameterSnapshot)
        if let projectID { projectIDBySession[session.id] = projectID }
        return Self.mapCabinet(cabinet, estimateID: session.id, projectID: projectID ?? Self.noProjectID,
                               sizeHint: sizeHint, openFields: override.openFields)
    }

    private func cabinetParameters() async -> CabinetParameters {
        if let cached = parametersCache { return cached }
        let seed = CabinetParameters.seed(pack, workshopFactors: workshopFactors)
        guard let values = await parameterPort?.parameters() else { return seed }
        let fetched = CabinetParameters.from(parameters: values, fallback: seed)
        parametersCache = fetched
        return fetched
    }

    func devicePrice(term: String) async -> Double? {
        if let articlePrices, let live = await articlePrices.purchaseNet(matching: term) {
            return live
        }
        return await devicePrices?.purchaseNet(matching: term)
    }

    func recordAdjustment(estimateID: String, factor: Double, ground: String, learn: Bool = false) async throws {
        let percentDelta = (factor - 1) * 100
        let shown = shownBySession[estimateID]

        _ = try learningStore.appendAdjustment(
            sessionID: estimateID,
            percentDelta: percentDelta,
            euroDelta: shown.map { $0.shown * Decimal(finite: factor) - $0.base },
            reason: .gutFeeling,
            target: .wholeEstimate,
            learn: learn,
            note: ground
        )

        guard let auditStore else { return }
        let projectID = projectIDBySession[estimateID] ?? estimateID
        let summary = EstimateNote("estimate.audit.adjusted", [String(Int(abs(percentDelta).rounded())), Self.directionKey(percentDelta), ground])
        try await auditStore.append(AuditEntry(
            actorUserID: actorUserID, projectID: projectID, action: .estimateAdjusted, summary: summary.json))
    }

    func learningSnapshot() async throws -> LearningSnapshot {
        let summary = try learningStore.summary()
        let factors = summary.activeFactors.map { factor in
            EstimateFactor(id: factor.id, reason: factor.reason, target: factor.target,
                             percent: factor.weightedPercentDelta, sampleCount: factor.sampleCount, status: factor.status)
        }
        let candidates = summary.candidates
            .filter { $0.status == .candidate || $0.status == .strongCandidate }
            .map { candidate in
                EstimateFactor(id: candidate.id, reason: candidate.reason, target: candidate.target,
                                 percent: candidate.weightedPercentDelta, sampleCount: candidate.sampleCount, status: candidate.status)
            }
        return LearningSnapshot(sessions: summary.sessions, adjustments: summary.adjustments, outliers: summary.outliers,
                                activeFactors: factors, candidates: candidates)
    }

    func promote(candidateID: String) async throws {
        let factor = try learningStore.promoteCalibration(candidateID: candidateID)

        guard let auditStore else { return }
        let summary = EstimateNote("estimate.audit.promoted", [
            factor.reason.localizationKey, factor.target.localizationKey,
            String(Int(abs(factor.weightedPercentDelta).rounded())), Self.directionKey(factor.weightedPercentDelta),
            String(factor.sampleCount),
        ])
        try await auditStore.append(AuditEntry(
            actorUserID: actorUserID, projectID: AppIdentity.estimateStoredName, action: .calibrationPromoted, summary: summary.json))
    }

    func recordCabinetCorrection(estimateID: String, targetKey: String, observedNet: Double, reason: AdjustmentReason, note: String, learn: Bool) async throws {
        guard let target = CabinetCalibrationTarget(key: targetKey) else {
            throw LearningFailure.unknownCabinetTarget(targetKey)
        }
        let adjustment = try learningStore.appendCabinetAdjustment(
            sessionID: estimateID, target: target, observedValue: observedNet,
            reason: reason, note: note, learn: learn)

        guard let auditStore else { return }
        let projectID = projectIDBySession[estimateID] ?? estimateID
        let summary = EstimateNote("estimate.audit.cabinetCorrected", [
            target.localizationKey, target.detail, String(Int(abs(adjustment.percentDelta).rounded())),
            Self.directionKey(adjustment.percentDelta), note.isEmpty ? reason.localizationKey : note,
        ])
        try await auditStore.append(AuditEntry(
            actorUserID: actorUserID, projectID: projectID, action: .estimateAdjusted, summary: summary.json))
    }

    static func directionKey(_ percentDelta: Double) -> String {
        if abs(percentDelta).rounded() == 0 { return "estimate.direction.unchanged" }
        return percentDelta > 0 ? "estimate.direction.higher" : "estimate.direction.cheaper"
    }

    static func map(_ result: EstimateResult, estimateID: String, projectID: String) -> CostEstimate {
        let mid = result.totalRange.expected.double
        let floor = (result.bottomUpCost?.total ?? 0).double
        return CostEstimate(
            estimateID: estimateID,
            projectID: projectID,
            minNet: result.totalRange.low.double,
            maxNet: result.totalRange.high.double,
            midNet: mid,
            confidence: result.confidence,
            evidenceCount: result.evidence.count,
            costFloor: floor,
            costFloorRatio: mid > 0 ? floor / mid : 0
        )
    }

    static func mapCabinet(_ estimate: CabinetEstimate, estimateID: String, projectID: String,
                           sizeHint: EstimateNote?, openFields: [String]) -> CostEstimate {
        var hints: [EstimateNote] = []
        if let sizeHint { hints.append(sizeHint) }
        hints.append(contentsOf: estimate.assumptions)
        hints.append(contentsOf: estimate.excludes.map(\.hint))
        if openFields.isEmpty == false {
            hints.append(EstimateNote(EstimateNote.openFieldsHint, openFields))
        }

        var lines: [EstimateBreakdownLine] = [
            EstimateBreakdownLine(label: EstimateNote("estimate.line.furniture"), amountNet: estimate.furnitureWithoutInstallation.double, kind: .estimated),
            EstimateBreakdownLine(label: EstimateNote("estimate.line.installation"), amountNet: estimate.installationShare.double, kind: .estimated),
        ]
        lines.append(contentsOf: estimate.excludes.map { EstimateBreakdownLine(label: $0.label, amountNet: nil, kind: .open) })

        return CostEstimate(
            estimateID: estimateID,
            projectID: projectID,
            minNet: estimate.range.low.double,
            maxNet: estimate.range.high.double,
            midNet: estimate.range.expected.double,
            confidence: cabinetConfidence,
            evidenceCount: 0,
            costFloor: 0,
            costFloorRatio: 0,
            modelLabel: EstimateNote("estimate.model.cabinet"),
            hints: hints,
            lines: lines,
            excludes: estimate.excludes.map(\.detail))
    }
}
