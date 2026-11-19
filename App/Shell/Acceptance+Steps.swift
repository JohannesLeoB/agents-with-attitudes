import AppKit
import Assistant
import Shell

extension Acceptance {
    var answer: ConversationTurn? {
        conversation.turns.last { $0.kind == .assistant || $0.kind == .failed }
    }

    func perform(_ step: AcceptanceScenario.Step) async throws {
        switch step.action {
        case "openBlob":
            if !desk.assistantOpen { desk.toggleAssistant() }
        case "closeBlob":
            desk.close()
        case "type":
            conversation.draft = step.text ?? ""
        case "send":
            session.askAssistant()
            try await until(step.seconds) { conversation.busy }
        case "waitIdle":
            try await until(step.seconds) { !conversation.busy }
        case "openAssistantArea":
            session.openAssistantArea()
        case "openArea":
            guard let area = step.area, desk.directory.areas.contains(where: { $0.id == area }) else { throw Failure(description: "area " + (step.area ?? "")) }
            desk.select(area)
        case "rate":
            guard let turn = answer, let feedback = Feedback(rawValue: step.feedback ?? "") else {
                throw Failure(description: "rate " + (step.feedback ?? ""))
            }
            session.rateAnswer(turn, feedback)
        case "previewFile":
            guard !session.conversationFiles.isEmpty else { throw Failure(description: "previewFile") }
            session.openConversationFiles()
        case "fold":
            let lane = try lane(step)
            if desk.widths.width(lane) > desk.measure.laneFolded { desk.toggleFold(lane) }
        case "unfold":
            desk.unfold(try lane(step))
        case "wait":
            try await rest(step.seconds)
        default:
            throw Failure(description: "do " + step.action)
        }
    }

    private func lane(_ step: AcceptanceScenario.Step) throws -> LaneKind {
        guard let lane = LaneKind(rawValue: step.lane ?? "") else { throw Failure(description: "lane " + (step.lane ?? "")) }
        return lane
    }
}
