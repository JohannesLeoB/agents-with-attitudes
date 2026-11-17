import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

@MainActor
struct AssistantPane: Pane {
    let session: AppSession

    private var chat: ChatState { session.conversation }

    var stackEmpty: Bool { EvidenceEngine.gather(chat.turns, plan: chat.current?.plan ?? []).isEmpty }

    var limits: AreaLimits {
        AreaLimits(minimum: [.leading: Tokens.Size.mailLaneMinimumLeft], maximum: [.leading: Tokens.Size.mailLaneMaximumLeft])
    }

    var brief: AreaBrief? { AppSession.brief(for: chat.touched) }

    func ownsHead(_ lane: LaneKind) -> Bool { true }

    func undo() -> Bool {
        guard case .deleted = chat.note else { return false }
        chat.undo()
        return true
    }

    func title(_ lane: LaneKind) -> PaneTitle? {
        switch lane {
        case .leading: .key("app.assistant")
        case .center: chat.current.map { .verbatim($0.title) } ?? .key("assistant.area.new")
        case .trailing: .key("app.assistant.lane.trailing")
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

struct AssistantRail: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    let lane: LaneKind
    let height: Double

    private var chat: ChatState { session.conversation }

    var body: some View {
        LaneRail(marks: marks)
    }

    private var marks: [RailMark] {
        let room = max(1, Int((height - Tokens.Size.stripReserveTop - Tokens.Size.stripReserveBottom) / Tokens.Size.rowHeight))
        switch lane {
        case .leading, .center:
            let fresh = RailMark(id: "new", face: .icon(.compose), help: appearance.text("assistant.area.new"), selected: false, accent: true) {
                chat.startNew()
                session.desk.unfold(.center)
            }
            return chat.conversations.prefix(room).map { conversation in
                RailMark(id: conversation.id.uuidString, face: .text(Initials.from(conversation.title)), help: Text(verbatim: conversation.title),
                         selected: conversation.id == chat.currentID) {
                    chat.open(conversation.id)
                    session.desk.unfold(.center)
                }
            } + [fresh]
        case .trailing:
            let files = session.conversationFiles
            let filed = files.isEmpty ? [] : [RailMark(id: "files", face: .icon(.doc), help: appearance.text("shell.answerFile.strip"),
                                                       selected: chat.preview != nil, count: Format.number(files.count)) {
                session.openConversationFiles()
            }]
            return filed + EvidenceEngine.gather(chat.turns, plan: chat.current?.plan ?? []).reversed().filter { $0.kind != .files }.map { evidence in
                RailMark(id: evidence.id, face: .icon(EvidenceLane.glyph(evidence.kind)), help: appearance.text(EvidenceLane.titleKey(evidence.kind)),
                         selected: false) { session.desk.unfold(.trailing) }
            }
        }
    }
}
