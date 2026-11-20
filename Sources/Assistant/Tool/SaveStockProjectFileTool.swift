import Foundation

public struct SaveStockProjectFileTool: ToolPort {
    private let stock: any StockDetailPort
    private let files: any StockFilePort
    private let text: any TextPort

    public init(stock: any StockDetailPort, files: any StockFilePort, text: any TextPort) {
        self.stock = stock
        self.files = files
        self.text = text
    }

    public static let toolName = "save_stock_project_file"
    public var name: String { Self.toolName }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] {
        [ToolParameter("name", required: true), ToolParameter("parts", required: true), ToolParameter("number")]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let name = input.text("name")
        guard !name.isEmpty else { return .failure("assistant.stock.propose.noName") }
        let parsed = StockProposalEngine.parse(input.text("parts"))
        guard !parsed.parts.isEmpty else { return .failure("assistant.stock.propose.noParts") }
        var lines: [StockProposalLine] = []
        var unknown: [String] = parsed.rejected
        for part in parsed.parts {
            guard let detail = await stock.detail(position: part.position) else { unknown.append("#\(part.position)"); continue }
            lines.append(StockProposalLine(position: part.position, name: detail.name, unit: detail.unit, qty: part.qty, available: detail.quantity))
        }
        guard !lines.isEmpty else { return ToolResult(.make("assistant.stock.propose.noneKnown", unknown.joined(separator: ", ")), isError: true) }
        var output: [Phrase] = [.make("assistant.stock.propose.head", name, String(lines.count))]
        for line in lines {
            output.append(.join([.make("assistant.stock.propose.line", String(line.position), line.name, String(line.qty), line.unit,
                                       String(line.available)),
                                 line.shortage > 0 ? .make("assistant.stock.missing", String(line.shortage)) : .raw(")")], ""))
        }
        if !unknown.isEmpty { output.append(.make("assistant.stock.propose.unknown", unknown.joined(separator: ", "))) }
        let fileName = StockProposalEngine.fileName(name, prefix: text.text("assistant.stock.propose.filePrefix", []),
                                                    unnamed: text.text("assistant.stock.file.unnamed", []))
        var draft = FileDraft(fileName: fileName, format: .csv, title: name,
                              content: StockProposalEngine.content(name: name, number: input.text("number"), lines: lines,
                                                                   header: text.text("assistant.stock.propose.csvHeader", [])))
        do {
            draft.savedPath = try await files.save(draft.content, name: draft.fileName, kind: .proposal).path
        } catch {
            return ToolResult(lines: output + [.make("assistant.stock.file.failed")], isError: true)
        }
        return ToolResult(lines: output + [.make("assistant.stock.file.savedProposal", draft.fullName)], cards: [.fileDraft(draft)])
    }
}
