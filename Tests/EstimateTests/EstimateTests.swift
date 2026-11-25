import Core
import Foundation
import GRDB
@testable import Storage
import XCTest
@testable import Estimate

private func numeric(_ decimal: Decimal) -> Double {
    NSDecimalNumber(decimal: decimal).doubleValue
}

private struct FixedPrice: ArticlePricePort {
    let price: Double?

    func purchaseNet(matching term: String) async -> Double? {
        price
    }
}

private struct FixedRows: AnchorRowsPort {
    let rows: [[String: String]]

    func fetchAnchorRows() async throws -> [[String: String]] {
        rows
    }
}

private let pack = EstimatePack.load(URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().appendingPathComponent("Resources/estimate_pack.json"))

private func front(_ id: String) -> FrontExecution {
    FrontExecution.named(id, in: pack) ?? FrontExecution(id: id)
}

final class EstimateTests: XCTestCase {
    private func engine(_ params: CabinetParameters = .seed(pack)) -> CabinetEngine {
        CabinetEngine(params: params, pack: pack)
    }

    func testNumberParserReadsGermanFormats() {
        XCTAssertEqual(NumberParser.decimal("1.234,56 €"), Decimal(string: "1234.56"))
        XCTAssertEqual(NumberParser.decimal("12,5"), Decimal(string: "12.5"))
        XCTAssertEqual(NumberParser.decimal("7.5"), Decimal(string: "7.5"))
        XCTAssertEqual(NumberParser.decimal("99 EUR"), Decimal(99))
        XCTAssertNil(NumberParser.decimal("  "))
        XCTAssertEqual(NumberParser.double("2,5"), 2.5)
        XCTAssertEqual(EstimateRequestParser(pack).parse("4 lfm Küche mit zwölf Schubladen").components.first?.drawerCount, 12)
        XCTAssertEqual(EstimateRequestParser(.empty).parse("4 lfm Küche mit zwölf Schubladen").components.first?.drawerCount, 0)
    }

    func testNoticeAmountRoundsHalfEvenAndRoundTripsJSON() {
        XCTAssertEqual(EstimateNote.amount(Decimal(string: "1234.5")!), "1234")
        XCTAssertEqual(EstimateNote.amount(Decimal(string: "1235.5")!), "1236")
        XCTAssertEqual(EstimateNote.fixed(0.85, digits: 2), "0.85")
        XCTAssertEqual(EstimateNote.measure(20), "20")
        XCTAssertEqual(EstimateNote.measure(1.55), "1.6")
        let notice = EstimateNote("estimate.test", ["a", "b"])
        XCTAssertEqual(EstimateNote(json: notice.json), notice)
        XCTAssertNil(EstimateNote(json: "not json"))
    }

    func testStochasticSingleLognormalMatchesIndependentReference() {
        let sigma = StochasticEngine.sigma(fromRelativeSpread: 0.2)
        let first = StochasticEngine.aggregate(components: [.init(median: 10000, sigma: sigma)])
        let second = StochasticEngine.aggregate(components: [.init(median: 10000, sigma: sigma)])
        XCTAssertEqual(first, second)
        XCTAssertEqual(first.low, 8147.327101881161, accuracy: 1e-6)
        XCTAssertEqual(first.median, 9996.724509551867, accuracy: 1e-6)
        XCTAssertEqual(first.mean, 10116.938611364641, accuracy: 1e-6)
        XCTAssertEqual(first.high, 12236.33393801274, accuracy: 1e-6)
        XCTAssertEqual(first.relativeWidth, 0.20451733126308194, accuracy: 1e-9)
    }

    func testCabinetEngineDrawersTravelAndWorkshopFactor() {
        let params = CabinetParameters.seed(pack, workshopFactors: WorkshopFactors(["stadler": 1.2]))
        let spec = CabinetSpec(cabinetCount: 7, frontExecution: front("linoleum"), drawersLegrabox: 4, drawersSolid: 2, distanceKm: 50, workshop: "Stadler GmbH")
        let estimate = engine(params).estimate(spec)
        XCTAssertEqual(numeric(estimate.drawers), 544, accuracy: 1e-9)
        XCTAssertEqual(numeric(estimate.travel), 160, accuracy: 1e-9)
        XCTAssertEqual(numeric(estimate.range.expected), 14366.8, accuracy: 1e-6)
        XCTAssertEqual(numeric(estimate.installationShare), 2031.1, accuracy: 1e-6)
        XCTAssertEqual(estimate.parameterSnapshot["werkstatt_faktor_stadler"], 1.2)
        XCTAssertEqual(estimate.parameterSnapshot["schub_legrabox_eur"], 70)
        XCTAssertEqual(estimate.parameterSnapshot["schub_holz_eur"], 132)
        XCTAssertEqual(estimate.parameterSnapshot["anfahrt_pro_km"], 8)
    }

    func testCabinetParametersFromOverridesKeepsFallbackForMissingKeys() {
        let params = CabinetParameters.from(
            parameters: ["fixkosten_sockel": 7000, "front_faktor_lack": 1.1, "werkstatt_faktor_x": 1.5, "band_low": 0.5],
            fallback: .seed(pack))
        XCTAssertEqual(params.fixedBase, 7000)
        XCTAssertEqual(params.variablePerCabinet, 685)
        XCTAssertEqual(params.frontMultiplier(for: front("lack")), 1.1)
        XCTAssertEqual(params.frontMultiplier(for: front("glas")), 1.25)
        XCTAssertEqual(params.workshopFactor(for: "X-Werkstatt"), 1.5)
        XCTAssertEqual(params.workshopFactor(for: nil), 1.0)
        XCTAssertEqual(params.bandLow, 0.5)
        XCTAssertEqual(params.bandHigh, 1.40)
        XCTAssertEqual(params.travelFreeKm, 30)
    }

    func testCabinetSpecFromComponentsCountsCabinetsAndSplitsDrawers() {
        let run = EstimateComponent(type: .baseCabinetRun, quantity: 4.2, unit: .runningMetre, drawerCount: 4, materials: ["eiche"], componentClass: .kitchenRun)
        let island = EstimateComponent(type: .island, quantity: 1.2, unit: .runningMetre, widthM: 1.2, componentClass: .island)
        let spec = engine().spec(components: [run, island], scope: ScopeFlags(), distanceKm: 12)
        XCTAssertEqual(spec.cabinetCount, 10)
        XCTAssertEqual(spec.frontExecution, front("furnier"))
        XCTAssertEqual(spec.drawersSolid, 4)
        XCTAssertEqual(spec.drawersLegrabox, 0)
        XCTAssertEqual(spec.distanceKm, 12)
        XCTAssertEqual(spec.installationBasis, .unknown)
        var scope = ScopeFlags()
        scope.includesInstallation = true
        XCTAssertEqual(engine().spec(components: [run], scope: scope, distanceKm: nil).installationBasis, .included)
    }

    func testFrontExecutionInferencePriorityOrder() {
        func infer(_ materials: Set<String>) -> String { FrontExecution.infer(from: materials, in: pack).id }
        XCTAssertEqual(infer(["edelstahl", "linoleum"]), "edelstahl")
        XCTAssertEqual(infer(["fenix"]), "linoleum")
        XCTAssertEqual(infer(["hochglanz"]), "lack")
        XCTAssertEqual(infer(["Eiche"]), "furnier")
        XCTAssertEqual(infer(["massiv"]), "massivholz")
        XCTAssertEqual(infer(["glas"]), "glas")
        XCTAssertEqual(infer(["mdf"]), "melamin")
        XCTAssertEqual(infer(["stein"]), "unbekannt")
        XCTAssertEqual(Set(pack.fronts.filter(\.thin).map(\.id)), ["lack", "edelstahl", "massivholz", "glas"])
        XCTAssertEqual(FrontExecution.infer(from: ["eiche"], in: .empty).id, "")
    }

    func testParserReadsRunMaterialsAndDrawers() {
        let request = EstimateRequestParser(pack).parse("Küche 4,2 lfm Linoleum mit 6 Schubkästen")
        XCTAssertEqual(request.components.count, 1)
        let run = request.components[0]
        XCTAssertEqual(run.type, .baseCabinetRun)
        XCTAssertEqual(run.quantity, 4.2)
        XCTAssertEqual(run.unit, .runningMetre)
        XCTAssertEqual(run.componentClass, .kitchenRun)
        XCTAssertEqual(run.drawerCount, 6)
        XCTAssertEqual(request.materials, ["linoleum"])
    }

    func testParserCapsImplausibleSizesAndKeepsMarkers() {
        let component = EstimateRequestParser(pack).parse("35 lfm Küchenzeile").components[0]
        XCTAssertEqual(component.quantity, 20)
        XCTAssertEqual(component.sizeQuality, .implausible)
        XCTAssertTrue(component.scopeNotes.contains(EstimateNote("estimate.note.sizeImplausible", ["35", "lfm", "20"])))
        let guessed = EstimateRequestParser(pack).parse("Küchenzeile mit Insel").components.first { $0.type == .baseCabinetRun }
        XCTAssertEqual(guessed?.quantity, 4)
        XCTAssertEqual(guessed?.sizeQuality, .estimated)
    }

    func testParserScopeFlagsAndFallbackComponent() {
        let scope = EstimateRequestParser(pack).parse("Küche 5 lfm ohne Geräte, ohne Arbeitsplatte, mit Montage und Lieferung").scope
        XCTAssertTrue(scope.excludesAppliances)
        XCTAssertTrue(scope.excludesWorktop)
        XCTAssertTrue(scope.includesInstallation)
        XCTAssertTrue(scope.includesDelivery)
        XCTAssertEqual(scope.notes.map(\.key), [
            "estimate.scope.appliancesExcluded", "estimate.scope.worktopExcluded",
            "estimate.scope.deliveryIncluded", "estimate.scope.installationIncluded",
        ])
        let unknown = EstimateRequestParser(pack).parse("hallo")
        XCTAssertEqual(unknown.components.map(\.type), [.other])
        XCTAssertEqual(unknown.scope.notes, [EstimateNote("estimate.scope.unmapped")])
    }

    func testAnchorLengthReadsMetersButNotMillimeters() {
        func anchor(_ title: String, _ quote: String = "") -> CandidateReleaseDecision {
            CandidateReleaseDecision(candidateID: "A", sourceFile: "f", page: 1, project: "p", component: "c", trade: "t", priceNetGuess: 1000, confidence: 0.5, duplicateCount: 0, currentStatus: "x", proposedStatus: "release_x", supersededBy: nil, decisionScore: 0.5, decisionReason: "", helpNeeded: "", title: title, evidenceQuote: quote, carryforwardRuleStatus: "", ruleSafePriceNet: nil, ruleNotes: "")
        }
        XCTAssertNil(anchor("Platte 19mm Eiche").lengthM)
        XCTAssertNil(anchor("Platte 19 mm").lengthM)
        XCTAssertEqual(anchor("Zeile 3,5 m Eiche").lengthM, 3.5)
        XCTAssertEqual(anchor("Zeile", "4 Meter Front").lengthM, 4)
        XCTAssertEqual(anchor("Zeile 2 lfm").lengthM, 2)
        XCTAssertNil(anchor("Fläche 5 m2").lengthM)
    }

    func testCarryforwardRuleFlagsSumLines() {
        XCTAssertTrue(CarryforwardRule.isForbiddenContext("Zwischensumme 1.200", words: pack.pricing.sumWords))
        XCTAssertTrue(CarryforwardRule.isForbiddenContext("zzgl. MwSt", words: pack.pricing.sumWords))
        XCTAssertFalse(CarryforwardRule.isForbiddenContext("Unterschrank 60 cm", words: pack.pricing.sumWords))
    }

    func testAnchorInflationFactorsAndYearParsing() {
        XCTAssertEqual(AnchorInflation.year(from: "12.03.2021"), 2021)
        XCTAssertNil(AnchorInflation.year(from: "12.03.1850"))
        XCTAssertEqual(AnchorInflation.year(from: "01.01.2100"), 2100)
        XCTAssertNil(AnchorInflation.year(from: "01.01.2101"))
        XCTAssertNil(AnchorInflation.year(from: nil))
        XCTAssertEqual(numeric(AnchorInflation.factor(offerYear: 2020, referenceYear: 2026)), pow(1.04, 6), accuracy: 1e-9)
        XCTAssertEqual(numeric(AnchorInflation.factor(offerYear: 2010, referenceYear: 2026)), pow(1.04, 6), accuracy: 1e-9)
        XCTAssertEqual(AnchorInflation.factor(offerYear: 2026, referenceYear: 2026), 1)
        XCTAssertEqual(AnchorInflation.factor(offerYear: nil, referenceYear: 2026), 1)
        XCTAssertEqual(AnchorInflation.confidenceFactor(offerYear: 2024, referenceYear: 2026), 0.88, accuracy: 1e-12)
        XCTAssertEqual(AnchorInflation.confidenceFactor(offerYear: 2000, referenceYear: 2026), 0.64, accuracy: 1e-12)
        XCTAssertEqual(AnchorInflation.confidenceFactor(offerYear: nil, referenceYear: 2026), 0.7)
    }

    func testEvidenceEngineAnchorsSingleBaseUnitOnSeedAnchors() throws {
        let request = EstimateRequestParser(pack).parse("60cm Unterschrank")
        let result = PriceEvidenceEngine(pack).estimate(request, anchors: try SeedAnchors(pack).activeAnchors(), factors: [])
        XCTAssertEqual(result.lines.count, 1)
        XCTAssertEqual(result.evidence.map(\.priceAnchorID), ["BASE_UC_060_DOOR_SHELF"])
        let band = result.lines[0].priceRange
        XCTAssertEqual(numeric(band.expected), 820, accuracy: 1e-6)
        XCTAssertEqual(numeric(band.low), 705.2, accuracy: 1e-6)
        XCTAssertEqual(numeric(band.high), 934.8, accuracy: 1e-6)
        XCTAssertEqual(result.baseTotalRange.low, 711)
        XCTAssertEqual(result.baseTotalRange.expected, 824)
        XCTAssertEqual(result.baseTotalRange.high, 944)
        XCTAssertEqual(result.totalRange, result.baseTotalRange)
        XCTAssertEqual(numeric(result.laborValue), 824 * 0.42, accuracy: 1e-9)
        XCTAssertEqual(result.confidence, 0.72947746064847, accuracy: 1e-9)
        XCTAssertTrue(result.dataGaps.isEmpty)
        XCTAssertEqual(numeric(result.bottomUpCost?.total ?? 0), 552.98524, accuracy: 1e-9)
        XCTAssertEqual(result.scopeNotes, [EstimateNote("estimate.scope.default")])
        XCTAssertEqual(result.lines[0].rationale.key, "estimate.rationale")
        XCTAssertEqual(result.lines[0].evidence[0].scope, "base_unit · rule_based_anchor")
    }

    func testEvidenceEngineReportsShortAndMissingEvidence() throws {
        let anchors = try SeedAnchors(pack).activeAnchors()
        let island = PriceEvidenceEngine(pack).estimate(EstimateRequestParser(pack).parse("Insel 2 x 1 m"), anchors: anchors, factors: [])
        XCTAssertEqual(island.lines.count, 1)
        XCTAssertEqual(island.lines[0].priceRange.expected, 0)
        XCTAssertEqual(island.baseTotalRange.expected, 0)
        XCTAssertEqual(island.dataGaps, [EstimateNote("estimate.gap.evidenceShort", ["1", "2", "estimate.componentType.island"]), EstimateNote("estimate.gap.belowFloor", ["2955"])])
        XCTAssertEqual(island.confidence, (0.58 * 0.1).squareRoot(), accuracy: 1e-12)

        let worktop = PriceEvidenceEngine(pack).estimate(EstimateRequestParser(pack).parse("Granit Arbeitsplatte"), anchors: anchors, factors: [])
        XCTAssertTrue(worktop.lines.isEmpty)
        XCTAssertEqual(worktop.dataGaps, [
            EstimateNote("estimate.gap.evidenceShort", ["0", "2", "estimate.componentType.stone_countertop"]),
            EstimateNote("estimate.gap.missingComponents", ["1"]),
        ])
        XCTAssertEqual(worktop.confidence, 0.1, accuracy: 1e-12)
        XCTAssertEqual(worktop.excludedRisks.count, 5)
    }

    func testEvidenceEngineAppliesOnlyActiveFactors() throws {
        let factor = ActiveFactor(candidateID: "C", reason: .gutFeeling, target: .wholeEstimate, multiplier: Decimal(string: "1.1")!, weightedPercentDelta: 10, sampleCount: 3)
        let inactive = ActiveFactor(candidateID: "D", reason: .marketPrice, target: .wholeEstimate, multiplier: 2, weightedPercentDelta: 100, sampleCount: 9, status: .inactive)
        let base = EstimateRequestParser(pack).parse("60cm Unterschrank")
        let anchors = try SeedAnchors(pack).activeAnchors()
        let plain = PriceEvidenceEngine(pack).estimate(base, anchors: anchors, factors: [])
        let tuned = PriceEvidenceEngine(pack).estimate(base, anchors: anchors, factors: [factor, inactive])
        XCTAssertEqual(tuned.baseTotalRange, plain.baseTotalRange)
        XCTAssertEqual(numeric(tuned.totalRange.expected), 824 * 1.1, accuracy: 1e-9)
        XCTAssertEqual(numeric(tuned.totalRange.low), 711 * 1.1, accuracy: 1e-9)
        XCTAssertEqual(numeric(tuned.totalRange.high), 944 * 1.1, accuracy: 1e-9)
        XCTAssertEqual(tuned.calibrationApplications.map(\.factorID), [factor.id])
        XCTAssertEqual(numeric(tuned.calibrationApplications[0].appliedDeltaNet), 82.4, accuracy: 1e-9)
    }

    func testResolverAddsDrawerAndLogisticsLines() {
        let request = EstimateRequestParser(pack).parse("Küche 4 lfm mit 6 Schubkästen und Insel 2 x 1 m")
        let requirements = ComponentResolveEngine(addonMaterials: pack.pricing.addonMaterials).resolve(request)
        XCTAssertEqual(requirements.map(\.component.type), [.baseCabinetRun, .drawerAddon, .island, .delivery])
        XCTAssertEqual(requirements[0].minEvidenceCount, 2)
        XCTAssertEqual(requirements[0].maxScaleFactor, 1.8)
        XCTAssertEqual(requirements[1].allowedComponentClasses, [.baseUnit])
        XCTAssertEqual(requirements[1].maxScaleFactor, 1.4)
        XCTAssertEqual(requirements[1].component.quantity, 6)
        XCTAssertEqual(requirements[3].allowedComponentClasses, [.logistics])
        XCTAssertEqual(requirements[3].component.unit, .scope)
    }

    private func offer(_ id: String, title: String, score: Double, confidence: Double = 0.5, price: Decimal = 1000, density: EquipmentDensity = .unknown) -> CandidateReleaseDecision {
        CandidateReleaseDecision(candidateID: id, sourceFile: "f", page: 1, project: "p", component: "", trade: "", priceNetGuess: price, confidence: confidence, duplicateCount: 0, currentStatus: "x", proposedStatus: "release_x", supersededBy: nil, decisionScore: score, decisionReason: "", helpNeeded: "", title: title, evidenceQuote: "", carryforwardRuleStatus: "", ruleSafePriceNet: nil, ruleNotes: "", componentClass: .kitchenRun, equipmentDensity: density)
    }

    private func runRequirement(quantity: Double, drawers: Int = 0) -> ComponentRequirement {
        let run = EstimateComponent(type: .baseCabinetRun, quantity: quantity, unit: .runningMetre, drawerCount: drawers, componentClass: .kitchenRun)
        return ComponentRequirement(component: run, allowedComponentClasses: [.kitchenRun], forbiddenComponentClasses: [], minEvidenceCount: 2, maxScaleFactor: 1.8)
    }

    func testCandidateSelectionScoresDensityAndDropsZeroScores() {
        let engine = ComponentEstimateEngine(cost: CostModel(pack.cost), pricing: pack.pricing)
        let ranked = engine.selectCandidates(for: runRequirement(quantity: 4), anchors: [
            offer("A", title: "60cm Zeile", score: 0.2),
            offer("B", title: "Zeile", score: 0.5),
            offer("Z", title: "Zeile", score: 0, confidence: 0),
        ])
        XCTAssertEqual(ranked.map(\.candidateID), ["B", "A"])
        let dense = engine.selectCandidates(for: runRequirement(quantity: 2, drawers: 6), anchors: [
            offer("N", title: "Zeile", score: 0.5, density: .none),
            offer("M", title: "Zeile", score: 0.5, density: .medium),
        ])
        XCTAssertEqual(dense.map(\.candidateID), ["M"])
    }

    func testOfferPriceScalesByLengthWithinBounds() {
        let engine = ComponentEstimateEngine(cost: CostModel(pack.cost), pricing: pack.pricing)
        let source = [offer("L", title: "Zeile 2 m", score: 0.5)]
        XCTAssertEqual(numeric(engine.price(requirement: runRequirement(quantity: 3), candidates: source)), 1500, accuracy: 1e-6)
        XCTAssertEqual(numeric(engine.price(requirement: runRequirement(quantity: 10), candidates: source)), 1800, accuracy: 1e-6)
        XCTAssertEqual(numeric(engine.price(requirement: runRequirement(quantity: 0.5), candidates: source)), 350, accuracy: 1e-6)
    }

    func testCorpusRowBecomesAnchorAndScopeDensityEnriches() async throws {
        let row = ["candidate_id": "X1", "price_net": "1.500,00", "confidence": "0,8", "component_class": "island", "materials": "eiche", "dimension_raw": "2 m", "page_start": "3", "supplier": "S"]
        let rows = [row, ["candidate_id": "X2", "price_net": "0"], ["candidate_id": "X3", "price_net": "5", "superseded_by_candidate": "X1"]]
        let store = AnchorStore(source: FixedRows(rows: rows), fallback: SeedAnchors(pack), pack: pack)
        let loaded = try await store.warmUp()
        XCTAssertEqual(loaded, 1)
        let anchors = try store.activeAnchors()
        XCTAssertEqual(anchors.filter { $0.sourceKind != .ruleBasedAnchor }.map(\.candidateID), ["X1"])
        XCTAssertEqual(anchors.first?.candidateID, "X1")
        let anchor = try XCTUnwrap(anchors.first)
        XCTAssertEqual(anchor.priceNetGuess, 1500)
        XCTAssertEqual(anchor.confidence, 0.8)
        XCTAssertEqual(anchor.page, 3)
        XCTAssertEqual(anchor.componentClass, .island)
        XCTAssertEqual(anchor.title, "island eiche 2 m")
        XCTAssertEqual(anchor.currentStatus, "release_candidate")
        let density = ScopeDensityEngine(csv: "candidate_id,equipment_density\nX1,high\nX9,bogus\n")
        XCTAssertEqual(density.enrich([anchor])[0].equipmentDensity, .high)
        XCTAssertEqual(ScopeDensityEngine(densityByCandidate: [:]).enrich([anchor])[0].equipmentDensity, .unknown)
    }

    func testLearningStoreOfferAndPdfAnchorChain() throws {
        let store = LearningStore(database: try SQLiteStore(path: ":memory:"))
        let offers = [
            SupplierOffer(sourceRecordID: "rec1", kind: .incoming, partner: "Tischlerei A", date: "03.05.2021", netEur: 1000, status: .accepted),
            SupplierOffer(sourceRecordID: "rec2", kind: .incoming, partner: "B", date: "", netEur: 500, status: .open),
            SupplierOffer(sourceRecordID: "rec3", kind: .outgoing, partner: "C", date: "", netEur: 500, status: .accepted),
        ]
        let report = try store.syncOffers(offers)
        XCTAssertEqual([report.fetched, report.imported, report.skippedNoSignal, report.skippedDuplicate], [3, 1, 2, 0])
        XCTAssertEqual(try store.syncOffers(offers).skippedDuplicate, 1)
        XCTAssertEqual(try store.pendingOffers().map(\.sourceRecordID), ["rec1"])
        XCTAssertTrue(try LearnedAnchorStore(store: store, referenceYear: 2026).activeAnchors().isEmpty)
        try store.confirmOffer(sourceRecordID: "rec1")
        XCTAssertTrue(try store.pendingOffers().isEmpty)
        let learned = try LearnedAnchorStore(store: store, referenceYear: 2026).activeAnchors()
        XCTAssertEqual(learned.count, 1)
        XCTAssertEqual(learned[0].candidateID, "LEARNED-rec1")
        XCTAssertEqual(learned[0].componentClass, .aggregateKitchen)
        XCTAssertEqual(numeric(learned[0].priceNetGuess), 1000 * pow(1.04, 5), accuracy: 1e-6)
        XCTAssertEqual(learned[0].confidence, 0.75 * 0.7, accuracy: 1e-12)

        let position = PdfPosition(id: "p1", sourceFile: "a.pdf", pageNumber: 2, title: "Insel", componentType: .island, netPrice: 4000, unit: "scope", quantity: 1, confidence: 0.9, extractedAt: Date())
        XCTAssertEqual(try store.importPdfPositions([position, position]).imported, 1)
        XCTAssertEqual(try store.pendingPdfPositions().map(\.id), ["p1"])
        XCTAssertTrue(try PdfAnchorStore(store: store).activeAnchors().isEmpty)
        try store.confirmPdfPosition(recordID: "p1")
        let pdf = try PdfAnchorStore(store: store).activeAnchors()
        XCTAssertEqual(pdf.count, 1)
        XCTAssertEqual(pdf[0].componentClass, .island)
        XCTAssertEqual(pdf[0].confidence, 0.9 * 0.85, accuracy: 1e-12)

        let composite = CompositeAnchorStore(primary: SeedAnchors(pack), learned: LearnedAnchorStore(store: store, referenceYear: 2026), pdfLearned: PdfAnchorStore(store: store))
        XCTAssertEqual(try composite.activeAnchors().count, 6 + 1 + 1)
    }

    func testEngineKitchenPathUsesCabinetModelAndStoresSession() async throws {
        let database = try SQLiteStore(path: ":memory:")
        let learning = LearningStore(database: database)
        let engine = EstimateEngine(anchors: SeedAnchors(pack), learningStore: learning, pack: pack)
        let estimate = try await engine.estimate(projectID: "P1", text: "Küche 4,2 lfm Linoleum")
        XCTAssertEqual(estimate.midNet, 11295, accuracy: 1e-6)
        XCTAssertEqual(estimate.minNet, 11295 * 0.72, accuracy: 1e-6)
        XCTAssertEqual(estimate.maxNet, 11295 * 1.40, accuracy: 1e-6)
        XCTAssertEqual(estimate.confidence, 0.65)
        XCTAssertEqual(estimate.projectID, "P1")
        XCTAssertEqual(estimate.modelLabel, EstimateNote("estimate.model.cabinet"))
        XCTAssertEqual(estimate.excludes.count, 3)
        XCTAssertEqual(estimate.lines.count, 5)
        XCTAssertEqual(estimate.lines[0].amountNet ?? 0, 11295 - 1871.1, accuracy: 1e-6)
        XCTAssertEqual(estimate.lines[1].amountNet ?? 0, 1871.1, accuracy: 1e-6)
        XCTAssertEqual(estimate.lines[2].kind, .open)
        XCTAssertEqual(estimate.hints.last, EstimateNote("estimate.hint.openFields", ["estimate.field.cabinetCount", "estimate.field.frontExecution", "estimate.field.workshop"]))
        XCTAssertEqual(try learning.summary().sessions, 1)

        let snapshotCount = try database.read { db in try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM carcass_session_snapshots") ?? 0 }
        XCTAssertEqual(snapshotCount, 1)
        let fixed = try await engine.estimate(projectID: nil, text: "Küche", override: EstimateOverride(cabinetCount: 5, frontExecution: "Edelstahl", workshop: "Stadler", distanceKm: 40))
        XCTAssertEqual(fixed.projectID, "no-project")
        XCTAssertEqual(fixed.midNet, 11546.25, accuracy: 1e-6)
        XCTAssertEqual(fixed.minNet, fixed.midNet * 0.62, accuracy: 1e-6)
        XCTAssertEqual(fixed.maxNet, fixed.midNet * 1.58, accuracy: 1e-6)
        XCTAssertFalse(fixed.hints.contains { $0.key == "estimate.hint.openFields" })
        let assumed = try await engine.estimate(projectID: nil, text: "Küche")
        XCTAssertEqual(assumed.hints.first, EstimateNote("estimate.hint.sizeMissing"))
        XCTAssertEqual(assumed.midNet, 11295, accuracy: 1e-6)
        let plain = try await engine.estimate(projectID: nil, text: "Küche 6 lfm Linoleum")
        let zero = try await engine.estimate(projectID: nil, text: "Küche 6 lfm Linoleum", override: EstimateOverride(cabinetCount: 0))
        XCTAssertEqual(zero.midNet, plain.midNet, accuracy: 1e-6)
        XCTAssertFalse(zero.hints.contains(EstimateNote("estimate.hint.sizeMissing")))
    }

    func testEngineEvidencePathLearningLoopAppliesPromotedFactor() async throws {
        let learning = LearningStore(database: try SQLiteStore(path: ":memory:"))
        let engine = EstimateEngine(anchors: SeedAnchors(pack), learningStore: learning, pack: pack)
        let first = try await engine.estimate(projectID: nil, text: "60cm Unterschrank")
        XCTAssertEqual(first.minNet, 711)
        XCTAssertEqual(first.midNet, 824)
        XCTAssertEqual(first.maxNet, 944)
        XCTAssertEqual(first.evidenceCount, 1)
        XCTAssertEqual(first.costFloor, 552.98524, accuracy: 1e-9)
        XCTAssertEqual(first.costFloorRatio, 552.98524 / 824, accuracy: 1e-9)

        for _ in 0..<2 {
            try await engine.recordAdjustment(estimateID: first.estimateID, factor: 1.1, ground: "g", learn: true)
        }
        var snapshot = try await engine.learningSnapshot()
        XCTAssertEqual(snapshot.sessions, 1)
        XCTAssertEqual(snapshot.adjustments, 2)
        XCTAssertTrue(snapshot.isEmpty)
        try await engine.recordAdjustment(estimateID: first.estimateID, factor: 1.1, ground: "g", learn: true)
        snapshot = try await engine.learningSnapshot()
        XCTAssertEqual(snapshot.candidates.map(\.id), ["CAL-gut_feeling-whole_estimate"])
        XCTAssertEqual(snapshot.candidates[0].status, .candidate)
        XCTAssertEqual(snapshot.candidates[0].sampleCount, 3)
        XCTAssertEqual(snapshot.candidates[0].percent, 10, accuracy: 1e-6)
        XCTAssertTrue(snapshot.activeFactors.isEmpty)

        try await engine.promote(candidateID: "CAL-gut_feeling-whole_estimate")
        snapshot = try await engine.learningSnapshot()
        XCTAssertEqual(snapshot.activeFactors.count, 1)
        XCTAssertEqual(snapshot.activeFactors[0].target, .wholeEstimate)
        let second = try await engine.estimate(projectID: nil, text: "60cm Unterschrank")
        XCTAssertEqual(second.midNet, 824 * 1.1, accuracy: 1e-4)
        XCTAssertEqual(second.minNet, 711 * 1.1, accuracy: 1e-4)
        XCTAssertEqual(second.maxNet, 944 * 1.1, accuracy: 1e-4)

        do {
            try await engine.promote(candidateID: "missing")
            XCTFail("expected failure")
        } catch {
            XCTAssertEqual(error as? LearningFailure, .candidateNotFound("missing"))
        }
        do {
            try await engine.recordAdjustment(estimateID: "nope", factor: 1.2, ground: "g", learn: false)
            XCTFail("expected failure")
        } catch {
            XCTAssertEqual(error as? LearningFailure, .sessionNotFound("nope"))
        }
    }

    func testPromotingTwiceAppliesTheFactorOnceAndRefusesPromotedCandidate() async throws {
        let learning = LearningStore(database: try SQLiteStore(path: ":memory:"))
        let engine = EstimateEngine(anchors: SeedAnchors(pack), learningStore: learning, pack: pack)
        let first = try await engine.estimate(projectID: nil, text: "60cm Unterschrank")
        for _ in 0..<3 {
            try await engine.recordAdjustment(estimateID: first.estimateID, factor: 1.1, ground: "g", learn: true)
        }
        try await engine.promote(candidateID: "CAL-gut_feeling-whole_estimate")
        do {
            try await engine.promote(candidateID: "CAL-gut_feeling-whole_estimate")
            XCTFail("expected failure")
        } catch {
            XCTAssertEqual(error as? LearningFailure, .candidateNotPromotable("CAL-gut_feeling-whole_estimate"))
        }
        try await engine.recordAdjustment(estimateID: first.estimateID, factor: 1.1, ground: "g", learn: true)
        try await engine.promote(candidateID: "CAL-gut_feeling-whole_estimate")
        XCTAssertEqual(try learning.activeFactors().count, 1)
        let second = try await engine.estimate(projectID: nil, text: "60cm Unterschrank")
        XCTAssertEqual(second.midNet, 824 * 1.1, accuracy: 1e-4)
    }

    func testEngineCabinetCorrectionLoopNeedsSnapshotAndKnownTarget() async throws {
        let learning = LearningStore(database: try SQLiteStore(path: ":memory:"))
        let engine = EstimateEngine(anchors: SeedAnchors(pack), learningStore: learning, pack: pack)
        let estimate = try await engine.estimate(projectID: nil, text: "Küche 4,2 lfm Linoleum")
        for _ in 0..<3 {
            try await engine.recordCabinetCorrection(estimateID: estimate.estimateID, targetKey: "variabel_pro_korpus", observedNet: 719.25, reason: .realOfferReceived, note: "", learn: true)
        }
        let (count, recordID, samples, status, current, proposed) = try learning.database.read { db in
            (
                try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM carcass_calibration_candidates") ?? 0,
                try String.fetchOne(db, sql: "SELECT recordID FROM carcass_calibration_candidates") ?? "",
                try Int.fetchOne(db, sql: "SELECT sampleCount FROM carcass_calibration_candidates") ?? 0,
                try String.fetchOne(db, sql: "SELECT status FROM carcass_calibration_candidates") ?? "",
                try Double.fetchOne(db, sql: "SELECT currentValue FROM carcass_calibration_candidates") ?? 0,
                try Double.fetchOne(db, sql: "SELECT proposedValue FROM carcass_calibration_candidates") ?? 0
            )
        }
        XCTAssertEqual(count, 1)
        XCTAssertEqual(recordID, "CARCASS-CAL-variabel_pro_korpus")
        XCTAssertEqual(samples, 3)
        XCTAssertEqual(status, "candidate")
        XCTAssertEqual(current, 685, accuracy: 1e-9)
        XCTAssertEqual(proposed, 685 * 1.05, accuracy: 1e-6)
        do {
            try await engine.recordCabinetCorrection(estimateID: estimate.estimateID, targetKey: "bogus", observedNet: 1, reason: .marketPrice, note: "", learn: false)
            XCTFail("expected failure")
        } catch {
            XCTAssertEqual(error as? LearningFailure, .unknownCabinetTarget("bogus"))
        }
        do {
            try await engine.recordCabinetCorrection(estimateID: estimate.estimateID, targetKey: "schub_holz_eur", observedNet: 1, reason: .marketPrice, note: "", learn: false)
            XCTFail("expected failure")
        } catch {
            XCTAssertEqual(error as? LearningFailure, .cabinetTargetNotInSession(key: "schub_holz_eur", sessionID: estimate.estimateID))
        }
        do {
            try await engine.recordCabinetCorrection(estimateID: "unknown", targetKey: "fixkosten_sockel", observedNet: 1, reason: .marketPrice, note: "", learn: false)
            XCTFail("expected failure")
        } catch {
            XCTAssertEqual(error as? LearningFailure, .cabinetSnapshotMissing("unknown"))
        }
    }

    func testEngineDevicePriceFallsBackToCatalogPrices() async throws {
        let learning = LearningStore(database: try SQLiteStore(path: ":memory:"))
        let live = EstimateEngine(anchors: SeedAnchors(pack), learningStore: learning, articlePrices: FixedPrice(price: 10), devicePrices: FixedPrice(price: 20), pack: pack)
        let fallback = EstimateEngine(anchors: SeedAnchors(pack), learningStore: learning, articlePrices: FixedPrice(price: nil), devicePrices: FixedPrice(price: 20), pack: pack)
        let none = EstimateEngine(anchors: SeedAnchors(pack), learningStore: learning, pack: pack)
        let liveValue = await live.devicePrice(term: "x")
        let fallbackValue = await fallback.devicePrice(term: "x")
        let noneValue = await none.devicePrice(term: "x")
        XCTAssertEqual(liveValue, 10)
        XCTAssertEqual(fallbackValue, 20)
        XCTAssertNil(noneValue)
    }
}
