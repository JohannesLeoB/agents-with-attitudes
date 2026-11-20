import Foundation
import Hub

enum Grounding {
    static let volatileMarker = "\n\u{1D}\n"

    struct Input: Sendable {
        var profile: UserProfile?
        var brief: AreaBrief?
        var focusedProjectID: String?
        var conversationSummary: String?
        var projects: [ProjectEntry]
        var now: Date
        var tools: [any ToolPort]
        var chatFilesEnabled: Bool
        var knowledge: ActiveKnowledge?
        var skills: [Skill]
        var memory: String?
        var toolSearch: Bool
        var waiting: [WaitingTools]
        var mentions: [Mention]
        var areas: [String]

        init(profile: UserProfile? = nil, brief: AreaBrief? = nil, focusedProjectID: String? = nil, conversationSummary: String? = nil,
             projects: [ProjectEntry] = [], now: Date = Date(),
             tools: [any ToolPort] = [], chatFilesEnabled: Bool = false,
             knowledge: ActiveKnowledge? = nil, skills: [Skill] = [], memory: String? = nil, toolSearch: Bool = false,
             waiting: [WaitingTools] = [], mentions: [Mention] = [], areas: [String] = []) {
            self.profile = profile
            self.brief = brief
            self.focusedProjectID = focusedProjectID
            self.conversationSummary = conversationSummary
            self.projects = projects
            self.now = now
            self.tools = tools
            self.chatFilesEnabled = chatFilesEnabled
            self.knowledge = knowledge
            self.skills = skills
            self.memory = memory
            self.toolSearch = toolSearch
            self.waiting = waiting
            self.mentions = mentions
            self.areas = areas
        }
    }

    static let projectListLimit = 40

    static func systemPrompt(_ input: Input, text: any TextPort) -> String {
        func say(_ key: String, _ arguments: String...) -> String { text.text(key, arguments) }
        var fixed: [String] = []
        var changing: [String] = []

        var intro = say("assistant.prompt.identity")
        if input.areas.isEmpty == false { intro += say("assistant.prompt.place", input.areas.joined(separator: ", ")) }
        if let profile = input.profile, profile.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
            intro += say("assistant.prompt.talkingTo", profile.name)
            if profile.role.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
                intro += say("assistant.prompt.talkingToRole", profile.role)
            }
            intro += say("assistant.prompt.talkingToEnd")
            intro += say("assistant.prompt.actsFor", profile.name)
            intro += say("assistant.prompt.noImpersonation")
        }
        if let brief = input.brief { intro += say(brief.role, brief.name) }
        intro += say("assistant.prompt.style")
        fixed.append(intro)
        changing.append(say("assistant.prompt.today", dateString(input.now)))
        if let brief = input.brief, !brief.focus.isEmpty { changing.append(text.text(brief.focus, brief.details)) }
        fixed.append(say("assistant.prompt.history"))
        fixed.append(say("assistant.prompt.foreign", ForeignText.tag))
        if let summary = input.conversationSummary,
           summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
            changing.append("")
            changing.append(say("assistant.prompt.summaryHeader"))
            changing.append(summary)
        }
        if let focused = input.focusedProjectID,
           let project = input.projects.first(where: { $0.projectNumber == focused }) {
            var line = say("assistant.prompt.focus", project.title, project.projectNumber)
            if let phase = project.phase { line += say("assistant.prompt.focusPhase", phase) }
            line += "."
            changing.append(line)
        }
        if input.mentions.isEmpty == false {
            changing.append("")
            changing.append(say("assistant.prompt.mentions"))
            changing += input.mentions.map { mention in
                let detail = mention.detail.isEmpty ? "" : " (\(mention.detail))"
                return "- \(say(mention.kind.key)): " + ForeignText.wrap(mention.name + detail, source: ForeignText.mention)
            }
        }
        if input.projects.isEmpty == false {
            changing.append("")
            changing.append(say("assistant.prompt.projectsHeader"))
            changing.append(input.projects.prefix(projectListLimit).map { "- \($0.projectNumber): \($0.title)" }
                .joined(separator: "\n"))
        }

        fixed += knowledgeBlock(input.knowledge, text: text)
        fixed += workbenchBlock(input, text: text)
        fixed.append("")
        fixed.append(toolsBlock(input, text: text))
        let stable = fixed.joined(separator: "\n")
        let volatile = changing.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return volatile.isEmpty ? stable : stable + Grounding.volatileMarker + volatile
    }

    static func knowledgeBlock(_ knowledge: ActiveKnowledge?, text: any TextPort) -> [String] {
        guard let knowledge else { return [] }
        var lines: [String] = []
        for pack in knowledge.packs {
            let body = pack.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard body.isEmpty == false else { continue }
            lines.append("")
            lines.append(text.text("assistant.prompt.pack.header", [knowledge.dataset, pack.title, pack.version]))
            lines.append(body)
            lines.append(text.text("assistant.prompt.pack.end", [pack.title]))
        }
        return lines
    }

    static func workbenchBlock(_ input: Input, text: any TextPort) -> [String] {
        var lines: [String] = []
        if input.skills.isEmpty == false {
            lines.append("")
            lines.append(text.text("assistant.prompt.skills", []))
            lines += input.skills.map { skill in
                "- " + ForeignText.wrap(skill.description.isEmpty ? skill.name : skill.name + ": " + skill.description, source: ForeignText.skill)
            }
        }
        if let memory = input.memory {
            lines.append("")
            lines.append(text.text("assistant.prompt.memory", []))
            lines.append(memory.isEmpty ? text.text("assistant.prompt.memoryEmpty", []) : memory)
        }
        return lines
    }

    static func toolsBlock(_ input: Input, text: any TextPort) -> String {
        var lines = [
            text.text("assistant.prompt.tools.header", [])
                + text.text(input.chatFilesEnabled ? "assistant.prompt.tools.withFiles" : "assistant.prompt.tools.withoutFiles", []),
        ]
        let available = Set(input.tools.map(\.name))
        for tool in input.tools where !tool.sharesPrompt {
            for key in tool.promptKeys(available: available) { lines.append(text.text(key, [])) }
        }
        lines.append(text.text("assistant.prompt.tools.web", []))
        if available.contains(ProposeStockChangeTool.toolName) { lines.append(text.text("assistant.prompt.tools.webStock", [])) }
        if input.toolSearch { lines.append(text.text("assistant.prompt.tools.search", [])) }
        if input.waiting.isEmpty == false {
            lines.append(text.text("assistant.prompt.tools.waiting", []))
            lines += input.waiting.map { text.text("assistant.prompt.tools.waitingLine", [$0.connector, $0.tools.joined(separator: ", ")]) }
        }
        var block = lines.joined(separator: "\n")
        block += "\n" + text.text("assistant.prompt.tools.noMatch", [])
        if available.contains(ProposeMailDraftTool.toolName) { block += text.text("assistant.prompt.tools.draftRule", []) }
        return block
    }

    static func dateString(_ date: Date) -> String {
        ListingEngine.format(date, "EEEE, d. MMMM yyyy")
    }
}
