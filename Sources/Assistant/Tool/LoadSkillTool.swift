import Foundation

public struct LoadSkillTool: ToolPort {
    private let skills: SkillStore

    public init(skills: SkillStore) {
        self.skills = skills
    }

    public static let toolName = "load_skill"

    public var name: String { Self.toolName }
    public var readsForeignText: Bool { true }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .earth }
    public var kit: ToolKit { .workbench }
    public var parameters: [ToolParameter] { [ToolParameter("name", required: true)] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let name = input.text("name")
        guard let skill = skills.skill(named: name) else {
            let known = skills.all().map(\.name)
            return .failure("assistant.skill.unknown", name, known.isEmpty ? "\u{2013}" : known.joined(separator: ", "))
        }
        return ToolResult(lines: [.make("assistant.skill.loaded", skill.name), .raw(skill.text)])
    }
}
