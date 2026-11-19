import Foundation

public struct StockReorderTool: ToolPort {
    private let stock: any StockNeedsPort
    private let files: any StockFilePort

    public init(stock: any StockNeedsPort, files: any StockFilePort) {
        self.stock = stock
        self.files = files
    }

    public var name: String { "list_reorder" }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] { [] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let lines = await stock.reorder(limit: .max)
        guard !lines.isEmpty else { return ToolResult(.make("assistant.stock.reorder.none")) }
        let phrases = lines.map { line -> Phrase in
            var text = "\u{2022} #\(line.position) \(line.name): bestellen \(line.suggested) \(line.unit) (Bestand \(line.quantity), \(line.reason))"
            if !line.link.isEmpty { text += " \(line.link)" }
            return .raw(text)
        }
        var draft = FileDraft(fileName: "nachbestellung", format: .csv, title: "Nachbestellung", content: await stock.reorderFile())
        do {
            draft.savedPath = try files.save(draft.content, name: draft.fileName, kind: .list).path
        } catch {
            return ToolResult(lines: [.make("assistant.stock.reorder.head", String(lines.count))] + phrases + [.make("assistant.stock.file.failed")])
        }
        return ToolResult(lines: [.make("assistant.stock.reorder.head", String(lines.count))] + phrases + [.make("assistant.stock.file.saved", draft.fullName)],
                          cards: [.fileDraft(draft)])
    }
}

public struct StockProjectsTool: ToolPort {
    private let stock: any StockNeedsPort

    public init(stock: any StockNeedsPort) {
        self.stock = stock
    }

    public var name: String { "list_stock_projects" }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .catalogEstimate }
    public var kit: ToolKit { .stock }
    public var manifestID: String { "ASSISTANT_STOCK" }
    public var activityKey: String { "assistant.activity.stock" }
    public var parameters: [ToolParameter] { [] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let projects = await stock.projects()
        guard !projects.isEmpty else { return ToolResult(.make("assistant.stock.projects.none")) }
        return ToolResult(lines: projects.map { project in
            let title = project.number.isEmpty ? project.name : "\(project.number) \u{00B7} \(project.name)"
            return .make("assistant.stock.projects.line", title, project.status, String(project.lines), String(project.shortages))
        })
    }
}

public struct StockNeedsTool: ToolPort {
    private let stock: any StockNeedsPort
    private let files: any StockFilePort

    public init(stock: any StockNeedsPort, files: any StockFilePort) {
        self.stock = stock
        self.files = files
    }

    public var name: String { "read_stock_needs" }
    public var access: ToolAccess { .read }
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
                var text = "\u{2022} #\(entry.position) \(entry.name): \(entry.needed) \(entry.unit) (\(entry.state)"
                if entry.assembly != 0 { text += ", Baugruppe #\(entry.assembly)" }
                text += entry.shortage > 0 ? ", es fehlen \(entry.shortage))" : ")"
                lines.append(.raw(text))
            }
            var draft = FileDraft(fileName: StockProposalEngine.fileName(title).replacingOccurrences(of: "projekt-", with: "projektliste-"),
                                  format: .csv, title: title, content: file)
            do {
                draft.savedPath = try files.save(draft.content, name: draft.fileName, kind: .list).path
            } catch {
                return ToolResult(lines: lines + [.make("assistant.stock.file.failed")])
            }
            return ToolResult(lines: lines + [.make("assistant.stock.file.saved", draft.fullName)], cards: [.fileDraft(draft)])
        }
    }
}

public struct ProposeProjectTool: ToolPort {
    private let stock: any StockDetailPort
    private let files: any StockFilePort

    public init(stock: any StockDetailPort, files: any StockFilePort) {
        self.stock = stock
        self.files = files
    }

    public var name: String { "propose_stock_project" }
    public var access: ToolAccess { .propose }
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
            output.append(.raw("\u{2022} #\(line.position) \(line.name): \(line.qty) \(line.unit) (vorhanden \(line.available)" + (line.shortage > 0 ? ", es fehlen \(line.shortage))" : ")")))
        }
        if !unknown.isEmpty { output.append(.make("assistant.stock.propose.unknown", unknown.joined(separator: ", "))) }
        var draft = FileDraft(fileName: StockProposalEngine.fileName(name), format: .csv, title: name,
                              content: StockProposalEngine.content(name: name, number: input.text("number"), lines: lines))
        do {
            draft.savedPath = try files.save(draft.content, name: draft.fileName, kind: .proposal).path
        } catch {
            return ToolResult(lines: output + [.make("assistant.stock.file.failed")], isError: true)
        }
        return ToolResult(lines: output + [.make("assistant.stock.file.savedProposal", draft.fullName)], cards: [.fileDraft(draft)])
    }
}
