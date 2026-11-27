public struct ProposeContactTool: ToolPort {
    public init() {}

    public static let toolName = "propose_contact"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .contacts }
    public var kit: ToolKit { .contacts }
    public var manifestID: String { "CONTACTS_CREATE" }
    public var parameters: [ToolParameter] {
        [
            ToolParameter("given_name", required: true), ToolParameter("family_name"), ToolParameter("email"),
            ToolParameter("phone"), ToolParameter("company"),
        ]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        guard let given = input.optionalText("given_name") else {
            return .failure("assistant.contactDraft.noName")
        }
        let draft = ContactDraft(givenName: given, familyName: input.optionalText("family_name"),
                                 email: input.optionalText("email"), phone: input.optionalText("phone"),
                                 organization: input.optionalText("company"))
        let summary = [draft.displayName, draft.email, draft.phone, draft.organization].compactMap { $0 }.joined(separator: " \u{00B7} ")
        return ToolResult(.make("assistant.contactDraft.google", summary),
                          cards: [.proposal(Proposal(action: .contact(draft), title: draft.displayName,
                                                     detail: [draft.organization, draft.email, draft.phone].compactMap { $0 }.joined(separator: " \u{00B7} ")))])
    }
}
