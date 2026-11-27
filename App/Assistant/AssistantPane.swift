import Assistant
import Design
import Shell
import SwiftUI

@MainActor
struct AssistantPane: Pane {
    let session: AppSession

    private var chat: ChatState { session.chat }

    var stackEmpty: Bool { EvidenceEngine.gather(chat.turns, steps: chat.current?.steps ?? []).isEmpty }

    var limits: AreaLimits {
        AreaLimits(minimum: [.leading: Tokens.Size.listLaneMinimum], maximum: [.leading: Tokens.Size.listLaneMaximum])
    }

    var brief: AreaBrief? { AppSession.brief(for: chat.touched) }

    func ownsHead(_ lane: LaneKind) -> Bool { true }

    var undoable: Bool {
        guard case .deleted = chat.note else { return false }
        return true
    }

    func undo() -> Bool {
        guard case .deleted = chat.note else { return false }
        chat.undo()
        return true
    }

    func title(_ lane: LaneKind) -> PaneTitle? {
        switch lane {
        case .leading: .key("area.assistant")
        case .center: chat.current.map { .verbatim($0.title) } ?? .key("assistant.area.new")
        case .trailing: .key("area.assistant.lane.trailing")
        }
    }

    func marks(_ lane: LaneKind, height: Double) -> AnyView? {
        AnyView(AssistantRail(session: session, lane: lane, height: height))
    }

    func content(_ lane: LaneKind) -> AnyView {
        switch lane {
        case .leading: AnyView(ConversationListLane(session: session))
        case .center: AnyView(ConversationLane(session: session))
        case .trailing: AnyView(EvidenceLane(session: session))
        }
    }
}
