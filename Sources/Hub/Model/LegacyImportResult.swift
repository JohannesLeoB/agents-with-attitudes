public struct LegacyImportResult: Equatable, Codable, Sendable {
    public enum Outcome: String, Codable, Sendable {
        case none
        case imported
        case partial
    }

    var outcome: Outcome
    var connectors = 0
    var slots = 0
    var reports = 0
    var settings = 0
    var costDays = 0
    var preferences = 0
    var skipped: [String] = []

    init(outcome: Outcome, skipped: [String] = []) {
        self.outcome = outcome
        self.skipped = skipped
    }

    private enum CodingKeys: String, CodingKey {
        case outcome, slots, reports, settings, costDays, preferences, skipped
        case connectors = "inlets"
    }
}
