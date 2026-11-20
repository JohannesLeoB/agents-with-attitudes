public struct ProposeMailDraftTool: ToolPort {
    public init() {}

    public static let toolName = "propose_mail_draft"
    public var name: String { Self.toolName }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .mail }
    public var kit: ToolKit { .mail }
    public var manifestID: String { "GMAIL_DRAFT_CREATE" }
    public var parameters: [ToolParameter] {
        [ToolParameter("subject", required: true), ToolParameter("text", required: true), ToolParameter("to")]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let subject = input.text("subject")
        let body = input.text("text")
        guard subject.isEmpty == false || body.isEmpty == false else { return .failure("assistant.draft.needContent") }
        let recipient = input.optionalText("to")
        let draft = MailDraft(to: recipient, subject: subject, body: body)
        let line: Phrase = recipient.map { .make("assistant.draft.readyTo", subject, $0) } ?? .make("assistant.draft.ready", subject)
        return ToolResult(line, cards: [.proposal(Proposal(action: .mailDraft(draft), title: subject, detail: recipient))])
    }
}
