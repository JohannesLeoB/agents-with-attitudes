import Estimate

public struct EstimateProjectTool: ToolPort {
    private let estimates: any EstimatePort

    public init(estimates: any EstimatePort) {
        self.estimates = estimates
    }

    public static let toolName = "estimate_project"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .estimate }
    public var manifestID: String { "KALKULATION_LOCAL" }
    public var runningKey: String { "assistant.running.estimate_project" }
    public var parameters: [ToolParameter] {
        [
            ToolParameter("description", required: true),
            ToolParameter("cabinet_count", kind: .integer),
            ToolParameter("front_finish"),
            ToolParameter("legrabox_drawers", kind: .integer),
            ToolParameter("wood_drawers", kind: .integer),
            ToolParameter("workshop"),
            ToolParameter("distance_km", kind: .number),
        ]
    }

    public func promptKeys(available: Set<String>) -> [String] {
        var keys = [promptKey]
        if available.contains(SearchCatalogTool.toolName) { keys.append(promptKey + ".catalog") }
        return keys
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let description = input.text("description")
        guard description.isEmpty == false else { return .failure("assistant.estimate.noDescription") }
        let override = EstimateOverride(
            cabinetCount: input.integer("cabinet_count"),
            frontExecution: input.optionalText("front_finish"),
            drawersLegrabox: input.integer("legrabox_drawers"),
            drawersSolid: input.integer("wood_drawers"),
            workshop: input.optionalText("workshop"),
            distanceKm: input.number("distance_km"))
        do {
            let estimate = try await estimates.estimate(projectID: scope.projectID, text: description, override: override)
            return ToolResult(lines: Self.summary(estimate), cards: Self.cards(estimate))
        } catch {
            return .failure("assistant.estimate.failed", error.localizedDescription)
        }
    }

    static func cards(_ estimate: CostEstimate) -> [ContentBlock] {
        var cards: [ContentBlock] = [.estimate(
            estimateID: estimate.estimateID, projectID: estimate.projectID, minNet: estimate.minNet,
            maxNet: estimate.maxNet, midNet: estimate.midNet, confidence: estimate.confidence,
            evidenceCount: estimate.evidenceCount)]
        if estimate.lines.isEmpty == false || estimate.excludes.isEmpty == false {
            cards.append(.estimateBreakdown(estimateID: estimate.estimateID, lines: estimate.lines, excludes: estimate.excludes))
        }
        return cards
    }

    static func summary(_ estimate: CostEstimate) -> [Phrase] {
        let low = ListingEngine.wholeNumber(estimate.minNet)
        let mid = ListingEngine.wholeNumber(estimate.midNet)
        let high = ListingEngine.wholeNumber(estimate.maxNet)
        var lines: [Phrase] = []
        if let model = estimate.modelLabel {
            lines.append(.join([.make("assistant.estimate.modelOpen"), .notice(model),
                                .make("assistant.estimate.modelClose", low, mid, high)], ""))
        } else {
            lines.append(.make("assistant.estimate.header", low, mid, high,
                               String(Int(estimate.confidence * 100)), String(estimate.evidenceCount)))
        }
        for line in estimate.lines {
            if let amount = line.amountNet, line.kind != .open {
                lines.append(.join([.raw("\u{2013} "), .notice(line.label),
                                    .make("assistant.estimate.lineAmount", ListingEngine.wholeNumber(amount))], ""))
            } else {
                lines.append(.join([.raw("\u{2013} "), .notice(line.label), .make("assistant.estimate.lineOpen")], ""))
            }
        }
        for hint in estimate.hints { lines.append(.join([.raw("\u{2022} "), .notice(hint)], "")) }
        return lines
    }
}
