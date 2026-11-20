import Foundation

public struct ListReorderTool: ToolPort {
    private let stock: any StockNeedsPort
    private let files: any StockFilePort
    private let text: any TextPort

    public init(stock: any StockNeedsPort, files: any StockFilePort, text: any TextPort) {
        self.stock = stock
        self.files = files
        self.text = text
    }

    public static let toolName = "list_reorder"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] { [] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let lines = await stock.reorder(limit: .max)
        guard !lines.isEmpty else { return ToolResult(.make("assistant.stock.reorder.none")) }
        let phrases = lines.map { line -> Phrase in
            let row = Phrase.make("assistant.stock.reorder.line", String(line.position), line.name, String(line.suggested), line.unit,
                                  String(line.quantity), line.reason)
            return line.link.isEmpty ? row : .join([row, .raw(line.link)], " ")
        }
        var draft = FileDraft(fileName: text.text("assistant.stock.reorder.fileName", []), format: .csv,
                              title: text.text("assistant.stock.reorder.fileTitle", []), content: await stock.reorderFile())
        do {
            draft.savedPath = try await files.save(draft.content, name: draft.fileName, kind: .list).path
        } catch {
            return ToolResult(lines: [.make("assistant.stock.reorder.head", String(lines.count))] + phrases + [.make("assistant.stock.file.failed")], isError: true)
        }
        return ToolResult(lines: [.make("assistant.stock.reorder.head", String(lines.count))] + phrases + [.make("assistant.stock.file.saved", draft.fullName)],
                          cards: [.fileDraft(draft)])
    }
}
