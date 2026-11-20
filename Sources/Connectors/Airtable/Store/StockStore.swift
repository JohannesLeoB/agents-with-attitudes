import Assistant
import Core

public actor StockStore: StockPort {
    static let tableName = "Lagerliste"

    private let fetch: any RecordFetchPort
    private let baseID: String
    private let table: String
    private var items: [StockItem] = []

    public init(fetch: any RecordFetchPort,
                baseID: String = CompanyValuesStore.valueOrEmpty("airtable.base.article_catalog"),
                table: String? = nil) {
        self.fetch = fetch
        self.baseID = baseID
        let configured = CompanyValuesStore.valueOrEmpty("airtable.table.stock_list")
        self.table = table ?? (configured.isEmpty ? Self.tableName : configured)
    }

    public func current() async -> WarehouseResult {
        if items.isEmpty == false { return .items(items) }
        do {
            let loaded = StockListEngine.items(from: try await fetch.fetchRecords(baseID: baseID, table: table))
            guard loaded.isEmpty == false else { return .empty }
            items = loaded
            return .items(loaded)
        } catch AirtableFailure.notConnected {
            return .notConnected
        } catch let failure as AirtableFailure {
            return .failed(failure.detail)
        } catch {
            return .failed(String(describing: error))
        }
    }
}
