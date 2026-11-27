import Assistant
import Chrome
import Design
import Mail
import Shell
import SwiftUI

@MainActor
struct InboxPane: Pane {
    let session: AppSession

    private var inbox: InboxState { session.inbox }

    var stackEmpty: Bool { inbox.stackCount == 0 }

    var badge: Int { inbox.totalUnread }

    var opened: Int { inbox.opened }

    var limits: AreaLimits {
        AreaLimits(minimum: [.leading: Tokens.Size.listLaneMinimum], maximum: [.leading: Tokens.Size.listLaneMaximum])
    }

    var toast: AnyView? { AnyView(MailToast(inbox: inbox)) }

    var toastKey: String? { inbox.toast.map { String($0.serial) } }

    var undoable: Bool { inbox.toast?.undoable == true }

    var brief: AreaBrief? { AreaBrief(role: "assistant.role.mail", kits: [.notes, .mail, .calendar, .contacts, .files, .projects, .workbench]) }

    var mention: Mention? {
        guard case .message(let id) = inbox.frontRef, let card = inbox.card(id) else { return nil }
        let sender = inbox.party(card.summary)
        return Mention(kind: .mail, key: id, name: card.summary.subject, detail: sender.name.isEmpty ? sender.address : sender.name)
    }

    func undo() -> Bool {
        guard inbox.toast?.undoable == true else { return false }
        Task { await inbox.undoToast() }
        return true
    }

    func ownsHead(_ lane: LaneKind) -> Bool { true }

    func title(_ lane: LaneKind) -> PaneTitle? {
        switch lane {
        case .leading: .key("mail.lane.title")
        case .center: inbox.currentFolderName.key.map(PaneTitle.key) ?? .verbatim(inbox.currentFolderName.text)
        case .trailing: nil
        }
    }

    func marks(_ lane: LaneKind, height: Double) -> AnyView? {
        AnyView(MarkList(session: session, lane: lane, height: height))
    }

    func content(_ lane: LaneKind) -> AnyView {
        AnyView(InboxLane(session: session, lane: lane))
    }
}

struct MarkList: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    let lane: LaneKind
    let height: Double

    var body: some View {
        let inbox = session.inbox
        LaneRail(marks: inbox.stripMarks(lane, room: LaneRail.room(height: height)).map { mark in
            RailMark(id: mark.id, face: mark.face, help: Text(verbatim: mark.help.resolved(appearance.string)),
                          selected: mark.selected, dot: mark.dot, accent: mark.accent) {
                session.desk.unfold(Self.revealed(mark.run))
                Task { await inbox.run(mark.run) }
            }
        })
    }

    private static func revealed(_ run: StripMark.Run) -> LaneKind {
        if case .folder = run { return .center }
        return .trailing
    }
}
