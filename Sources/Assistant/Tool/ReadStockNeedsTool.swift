import Foundation

public struct ReadStockNeedsTool: ToolPort {
    private let stock: any StockNeedsPort
    private let files: any StockFilePort
    private let text: any TextPort

    public init(stock: any StockNeedsPort, files: any StockFilePort, text: any TextPort) {
        self.stock = stock
        self.files = files
        self.text = text
    }

    public static let toolName = "read_stock_needs"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] { [ToolParameter("project", required: true)] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let query = input.text("project")
        guard !query.isEmpty else { return .failure("assistant.stock.needs.noProject") }
        switch await stock.needs(project: query) {
        case .notFound:
            return ToolResult(.make("assistant.stock.needs.notFound", query))
        case .ambiguous(let titles):
            return ToolResult(.make("assistant.stock.needs.ambiguous", query, titles.joined(separator: " \u{00B7} ")))
        case .found(let title, let status, let entries, let file):
            let missing = entries.filter { $0.shortage > 0 }
            var lines: [Phrase] = [.make("assistant.stock.needs.head", title, status, String(entries.count), String(missing.count))]
            for entry in entries {
                var row: [Phrase] = [.make("assistant.stock.needs.line", String(entry.position), entry.name, String(entry.needed), entry.unit,
                                           entry.state)]
                if entry.assembly != 0 { row.append(.make("assistant.stock.needs.assembly", String(entry.assembly))) }
                row.append(entry.shortage > 0 ? .make("assistant.stock.missing", String(entry.shortage)) : .raw(")"))
                lines.append(.join(row, ""))
            }
            let name = StockProposalEngine.fileName(title, prefix: text.text("assistant.stock.needs.filePrefix", []),
                                                    unnamed: text.text("assistant.stock.file.unnamed", []))
            var draft = FileDraft(fileName: name, format: .csv, title: title, content: file)
            do {
                draft.savedPath = try await files.save(draft.content, name: draft.fileName, kind: .list).path
            } catch {
                return ToolResult(lines: lines + [.make("assistant.stock.file.failed")], isError: true)
            }
            return ToolResult(lines: lines + [.make("assistant.stock.file.saved", draft.fullName)], cards: [.fileDraft(draft)])
        }
    }
}
