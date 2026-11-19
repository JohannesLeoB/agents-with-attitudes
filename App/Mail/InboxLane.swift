import Assistant
import Chrome
import Core
import Design
import Hub
import Mail
import Shell
import SwiftUI

struct InboxLane: View {
    let session: AppSession
    let lane: LaneKind

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var content: some View {
        switch lane {
        case .leading: FolderLane(session: session)
        case .center: MessageLane(session: session).switchGlass()
        case .trailing: StackLane(session: session).switchGlass()
        }
    }
}

@MainActor
struct InboxPane: Pane {
    let session: AppSession

    private var inbox: InboxState { session.inbox }

    var stackEmpty: Bool { inbox.stackCount == 0 }

    var badge: Int { inbox.totalUnread }

    var opened: Int { inbox.opened }

    var limits: AreaLimits {
        AreaLimits(minimum: [.leading: Tokens.Size.mailLaneMinimumLeft], maximum: [.leading: Tokens.Size.mailLaneMaximumLeft])
    }

    var toast: AnyView? { AnyView(MailToast(inbox: inbox)) }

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
        LaneRail(marks: inbox.stripMarks(lane, height: height).map { mark in
            RailMark(id: mark.id, face: mark.face, help: Text(verbatim: FolderTitle.text(mark.help, localized: appearance.string)),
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

struct FolderLane: View {
    let session: AppSession
    @Environment(\.appearance) private var appearance
    @State private var scrolled = false

    private var inbox: InboxState { session.inbox }

    private var desk: DeskState { session.desk }

    private var current: Connector? { inbox.selectedAccount }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                head
                list
            }
            .switchGlass()
            AccountDeck(session: session)
        }
    }

    private var head: some View {
        LaneHead(scrolled: scrolled, lane: .leading, fold: LaneFold(desk: desk, lane: .leading, name: appearance.string("mail.lane.title"))) {
            if let current {
                let display = session.settings.display(current.id)
                HeaderTitle(text: Text(verbatim: current.shownName(display, appearance: appearance)), help: Text(verbatim: current.account),
                            menuTitle: appearance.text("settings.account.show")) {
                    MailboxMenu.entries(for: current, current: display, appearance: appearance) {
                        session.settings.setDisplay($0, for: current.id)
                    }
                }
            } else {
                HeaderTitle(text: appearance.text("mail.lane.title"))
            }
        }
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(inbox.folderRows) { row in
                    let live: Bool = switch inbox.listState {
                    case .loading, .notConnected: false
                    default: true
                    }
                    LaneRow(glyph: row.glyph, label: name(row), selected: row.selected,
                            count: live && row.count > 0 ? Format.number(row.count) : nil,
                            countTone: row.selected ? \.onInverseSecondary : row.attention ? \.signal : \.inkTertiary) {
                        Task { await inbox.selectFolder(row.folder.id) }
                    }
                }
                labels
            }
            .padding(.horizontal, Raster.listInset)
            .padding(.vertical, Raster.contentTop)
        }
        .scrollIndicators(.hidden)
        .scrollEdge($scrolled)
    }

    @ViewBuilder
    private var labels: some View {
        let rows = inbox.labelRows
        if !rows.isEmpty {
            if inbox.showsLabelHeading {
                SectionHead(text: appearance.text("mail.lane.labels"))
            }
            ForEach(rows) { row in
                LaneRow(glyph: row.glyph, label: labelName(row, among: rows), selected: row.selected, count: nil) {
                    Task { await inbox.selectFolder(row.folder.id) }
                }
            }
        }
    }

    private func labelName(_ row: FolderEntry, among rows: [FolderEntry]) -> Text {
        let name = Text(verbatim: row.folder.name)
        guard rows.filter({ $0.folder.name == row.folder.name }).count > 1 else { return name }
        let separator: Character = row.folder.id.contains("/") ? "/" : "."
        guard let parent = row.folder.id.split(separator: separator).dropLast().last else { return name }
        var quiet = AttributedString(" \u{00B7} " + parent)
        quiet.foregroundColor = appearance.color(row.selected ? \.onInverseSecondary : \.inkTertiary)
        return Text(AttributedString(row.folder.name) + quiet)
    }

    private func name(_ row: FolderEntry) -> Text {
        row.folder.role == .other ? Text(verbatim: row.folder.name) : appearance.text(row.folder.role.nameKey)
    }
}

struct MailToast: View {
    @Environment(\.appearance) private var appearance
    let inbox: InboxState

    var body: some View {
        if let toast = inbox.toast {
            ToastView(message: text(toast),
                      undoLabel: label(toast),
                      onUndo: act(toast), failed: toast.kind.failed,
                      lasts: toast.lasts.map { Double($0.components.seconds) },
                      onDismiss: { inbox.dismissToast(toast.serial) })
                .id(toast.serial)
        }
    }

    private func label(_ toast: Toast) -> Text? {
        if toast.retries { return appearance.text(toast.kind.retryKey) }
        return toast.undoable ? appearance.text("mail.toast.undo") : nil
    }

    private func act(_ toast: Toast) -> (() -> Void)? {
        if toast.retries { return { Task { await inbox.retryToast() } } }
        return toast.undoable ? { Task { await inbox.undoToast() } } : nil
    }

    private func text(_ toast: Toast) -> Text {
        if let date = toast.kind.date {
            return Text(verbatim: appearance.format(toast.kind.key, MessageDate.plan(date, now: inbox.now, appearance: appearance)))
        }
        if let count = toast.kind.count { return Text(verbatim: appearance.format(toast.kind.key, String(count))) }
        if let name = toast.kind.name { return Text(verbatim: appearance.format(toast.kind.key, name)) }
        return appearance.text(toast.kind.key)
    }
}

private struct SwitchGlass: ViewModifier {
    @Environment(\.appearance) private var appearance
    @Environment(\.session) private var session

    func body(content: Content) -> some View {
        let on = session?.mailboxSwitching ?? false
        let timing = on ? appearance.ease(Tokens.Duration.switchIn, Tokens.Easing.glassIn) : appearance.ease(Tokens.Duration.switchOut, Tokens.Easing.glassOut)
        content.overlay {
            Rectangle()
                .fill(appearance.color(\.lane).opacity(Tokens.Opacity.switchGlass))
                .opacity(on ? 1 : 0)
                .animation(timing, value: on)
                .allowsHitTesting(false)
        }
    }
}

extension View {
    func switchGlass() -> some View {
        modifier(SwitchGlass())
    }
}

extension InboxState {
    func extend(_ window: inout Int, total: Int) {
        if window < total {
            window += SheetValues.listWindowStep
        } else if listTail != nil {
            Task { await loadTail() }
        }
    }
}
