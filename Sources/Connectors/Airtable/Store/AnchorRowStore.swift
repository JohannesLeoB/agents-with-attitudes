import Core
import Estimate

public struct AnchorRowStore: AnchorRowsPort {
    private let fetch: any RecordFetchPort
    private let baseID: String
    private let table: String

    /// The company's table of price anchors in its estimation base, as company.json names it; empty when it has none.
    public static var companyTable: String { CompanyValuesStore.valueOrEmpty("airtable.table.price_anchors") }

    public init(fetch: any RecordFetchPort,
                baseID: String = CompanyValuesStore.valueOrEmpty("airtable.base.estimation_model"),
                table: String = AnchorRowStore.companyTable) {
        self.fetch = fetch
        self.baseID = baseID
        self.table = table
    }

    public func fetchAnchorRows() async throws -> [[String: String]] {
        try await fetch.fetchRecords(baseID: baseID, table: table).map { record in
            record.fields.mapValues { $0.anyStringValue ?? $0.firstArrayValue ?? "" }
        }
    }
}
