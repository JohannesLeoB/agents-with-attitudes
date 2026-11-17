import AppKit
import Chrome
import Core
import Design
import Mail
import Shell
import SwiftUI

struct MessageLane: View {
    let session: AppSession
    @Environment(\.appearance) private var appearance
    @State private var scrolled = false
    @State private var text = ""
    @State private var filterAnchor = AnchorBox()
    @State private var window = SheetValues.listWindow

    private static let relative: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter
    }()

    private var inbox: InboxState { session.inbox }

    private var desk: DeskState { session.desk }

    private var title: String { FolderTitle.text(inbox.currentFolderName, localized: appearance.string) }

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                header(width: proxy.size.width)
                if inbox.outboxUnsaved > 0 {
                    unsavedOutbox
                } else if case .offline = inbox.listState {
                    offline
                } else if let address = inbox.expiredAddress {
                    expired(address)
                } else if inbox.currentFolder?.role == .later {
                    laterNotice
                }
                content(width: proxy.size.width)
            }
        }
        .onChange(of: inbox.selectedFolder) {
            text = ""
            window = SheetValues.listWindow
        }
        .onChange(of: inbox.selectedInlet) { window = SheetValues.listWindow }
        .onChange(of: inbox.searching) { _, on in if !on { text = "" } }
        .onChange(of: text) { Task { await inbox.type(text) } }
    }

    private func header(width: Double) -> some View {
        let maxed = desk.laneMode(desk.currentID).maximized == .center
        let tilesShown = inbox.offersTiles && (width >= SheetValues.tilesBreakpoint || inbox.tiles)
        let picking = inbox.picking
        return LaneHead(scrolled: scrolled, lane: .center, search: picking ? nil : search, filter: picking ? nil : filter(width: width),
                        view: tilesShown ? tilesTool : nil,
                        fold: LaneFold(desk: desk, lane: .center, name: title, grows: !(width < SheetValues.tilesBreakpoint && inbox.tiles && !maxed))) {
            if picking {
                HeaderTitle(text: Text(verbatim: appearance.format("mail.pick.count", Format.number(inbox.pickedInList.count))))
            } else {
                HeaderTitle(text: Text(verbatim: title), count: folderCount)
            }
        } actions: {
            if picking { pickTools }
        }
    }

    private var folderCount: String? {
        guard let count = inbox.folderRows.first(where: \.selected)?.count, count > 0 else { return nil }
        return Format.number(count)
    }

    private var tilesTool: HeadTool {
        HeadTool(help: appearance.string(inbox.tiles ? "mail.tiles.list" : "mail.tiles.grid"), glyph: .grid, selected: inbox.tiles) {
            inbox.toggleTiles()
        }
    }

    private var search: HeadSearch {
        let here = inbox.scope == .here
        let placeholder = here ? appearance.format("mail.search.placeholder.here", title) : appearance.string("mail.search.placeholder.all")
        let scope = SearchScope(label: Text(verbatim: here ? appearance.format("mail.search.scope.here", title) : appearance.string("mail.search.scope.all")),
                                help: Text(verbatim: here ? appearance.format("mail.search.tip.here", title) : appearance.format("mail.search.tip.all", title))) {
            Task { await inbox.toggleScope() }
        }
        return HeadSearch(query: $text, active: inbox.searching, placeholder: Text(verbatim: placeholder), labelKey: "mail.search.label",
                          openHelp: appearance.string("mail.search.open"), closeHelp: appearance.string("mail.search.close"),
                          scope: inbox.offersScope ? scope : nil,
                          toggle: { Task { await inbox.setSearching(!inbox.searching) } },
                          submit: { Task { await inbox.submit(text) } })
    }

    private func filter(width: Double) -> HeadTool {
        let on = inbox.filter != .all
        let help = on ? appearance.format("mail.filter.named", filterName(inbox.filter)) : appearance.string("mail.filter")
        return HeadTool(help: help, glyph: .filter, selected: on,
                        label: width >= Tokens.Size.breakpointFilterLabel ? Text(verbatim: filterName(inbox.filter)) : nil,
                        anchor: filterAnchor, action: openFilter)
    }

    private func filterName(_ filter: InboxFilter) -> String {
        switch filter {
        case .all: appearance.string("mail.filter.all")
        case .unread: appearance.string("mail.filter.unread")
        case .attachments: appearance.string("mail.filter.attachments")
        }
    }

    private func openFilter() {
        let entries = InboxFilter.allCases.map { option in
            MenuEntry.row(MenuItem(id: filterName(option), label: Text(verbatim: filterName(option)),
                                   check: inbox.filter == option ? appearance.text("mail.menu.check") : nil) { inbox.setFilter(option) })
        }
        filterAnchor.showMenu(entries)
    }

    @ViewBuilder
    private var pickTools: some View {
        let all = inbox.pickedInList.count == inbox.rows.count
        SymbolButton(help: appearance.string(all ? "mail.pick.none" : "mail.pick.all"), glyph: .list) { inbox.pickAllToggle() }
        SymbolButton(help: appearance.string("mail.pick.read"), glyph: .envelope) { Task { await inbox.bulk(.read) } }
        if inbox.offersArchive {
            SymbolButton(help: appearance.string("mail.action.archive"), glyph: .archive) { Task { await inbox.bulk(.archive) } }
        }
        if inbox.currentFolder?.role != .trash {
            SymbolButton(help: appearance.string("mail.action.trash"), glyph: .trash, tone: \.signal) { Task { await inbox.bulk(.trash) } }
        }
        SymbolButton(help: appearance.string("mail.pick.clear"), glyph: .close) { inbox.clearPicked() }
            .keyboardShortcut(.cancelAction)
    }

    private var offline: some View {
        Notice(kind: .warning, title: appearance.text("mail.notice.offline.title"), text: appearance.text("mail.notice.offline.text"),
               glyph: { Glyph(.alert) },
               actions: { TextButton(label: appearance.text("mail.list.failed.act"), kind: .accent) { Task { await inbox.loadSelection() } } })
            .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            .padding(.top, CGFloat(Tokens.Spacing.step8))
    }

    private var laterNotice: some View {
        Notice(kind: .warning, title: appearance.text("mail.later.notice.title"), text: appearance.text("mail.later.notice.text"),
               glyph: { Glyph(.clock) },
               actions: { EmptyView() })
            .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            .padding(.top, CGFloat(Tokens.Spacing.step8))
    }

    private var unsavedOutbox: some View {
        Notice(kind: .failure, title: appearance.text("mail.notice.outboxUnsaved.title"),
               text: Text(verbatim: appearance.format("mail.notice.outboxUnsaved.text", Format.number(inbox.outboxUnsaved))),
               glyph: { Glyph(.alert) },
               actions: { TextButton(label: appearance.text("mail.draft.saveFailed.retry"), kind: .accent) { inbox.resaveOutbox() } })
            .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            .padding(.top, CGFloat(Tokens.Spacing.step8))
    }

    private func expired(_ address: String) -> some View {
        Notice(kind: .failure, title: Text(verbatim: appearance.format("mail.list.signInExpired", address)),
               text: appearance.text("mail.list.signInExpired.text"),
               glyph: { Glyph(.alert) },
               actions: { TextButton(label: appearance.text("settings.action.reconnect"), kind: .accent) { openExpired() } })
            .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            .padding(.top, CGFloat(Tokens.Spacing.step8))
    }

    private func openExpired() {
        if let service = inbox.fixCard(in: session.assembly.catalog) { session.openSettingsCard(.service(service)) } else { session.openMailCard(of: inbox.selectedAccount) }
    }

    @ViewBuilder
    private func content(width: Double) -> some View {
        if let kind = inbox.emptyKind {
            state(kind)
        } else if inbox.tiles && inbox.offersTiles {
            MessageTiles(session: session, window: $window)
        } else {
            rows(width: width)
        }
    }

    private func rows(width: Double) -> some View {
        let listed = inbox.rowWindow(limit: window + 1)
        let items = listed.items
        let picking = inbox.picking
        let spacer = ListWindowEngine.spacer(count: listed.total, window: window, estimate: Tokens.Size.mailRowEstimate)
        return ScrollView {
            LazyVStack(spacing: 0) {
                if !inbox.typed.isEmpty, listed.total > 0 {
                    SectionHead(text: Text(verbatim: appearance.format("mail.search.results", Format.number(inbox.resultCount(loaded: listed.total)))))
                }
                ForEach(Array(items.prefix(window).enumerated()), id: \.element.id) { index, item in
                    let next = items.indices.contains(index + 1) ? items[index + 1] : nil
                    InboxRow(session: session, item: item,
                             separated: next != nil && !item.selected && next?.selected != true,
                             wide: width >= Tokens.Size.breakpointAttachments,
                             picking: picking)
                }
                if let tail = inbox.listTail, window >= listed.total {
                    let loading = inbox.listState == .loadingMore
                    TextButton(label: appearance.text(loading ? "mail.list.loadingMore" : tail.key), kind: .quiet) {
                        if !loading { Task { await inbox.loadTail() } }
                    }
                        .frame(maxWidth: .infinity)
                        .padding(.top, CGFloat(Tokens.Spacing.step16))
                        .padding(.bottom, CGFloat(Tokens.Spacing.step8))
                }
                Color.clear
                    .frame(height: CGFloat(spacer))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Raster.listInset)
            .padding(.vertical, Raster.contentTop)
        }
        .scrollIndicators(.automatic)
        .scrollEdge($scrolled)
        .loadsAhead(spacer: spacer) { inbox.extend(&window, total: listed.total) }
    }

    @ViewBuilder
    private func state(_ kind: EmptyKind) -> some View {
        switch kind {
        case .loading(let progress):
            ContentPlaceholder(loading: loadingText(progress))
        case .notConnected:
            ContentPlaceholder(kind: .permissionRequired, title: appearance.text("mail.list.notConnected"),
                               text: appearance.text("mail.list.notConnected.text"),
                               glyph: { Glyph(.envelope) },
                               action: { TextButton(label: appearance.text("mail.list.notConnected.act"), kind: .accent) { session.openMailCard(of: inbox.selectedAccount) } })
        case .failed(let last):
            ContentPlaceholder(kind: .failed, title: appearance.text("mail.list.failed"), text: failedText(last), glyph: { Glyph(.alert) },
                               action: { TextButton(label: appearance.text("mail.list.failed.act")) { Task { await inbox.loadSelection() } } })
        case .noResults(let query, let folder):
            ContentPlaceholder(kind: .noResults,
                               text: Text(verbatim: appearance.format("mail.list.emptySearch", query, FolderTitle.text(folder, localized: appearance.string))),
                               glyph: { Glyph(.search) },
                               action: { TextButton(label: appearance.text("mail.list.emptySearch.act")) { text = ""; Task { await inbox.submit("") } } })
        case .noFilterMatch:
            ContentPlaceholder(kind: .noResults, text: appearance.text("mail.list.noFilterMatch"), glyph: { Glyph(.filter) },
                               action: { TextButton(label: appearance.text("mail.list.noFilterMatch.act")) { inbox.setFilter(.all) } })
        case .empty:
            ContentPlaceholder(kind: .empty, text: appearance.text(emptyKey), glyph: { Glyph(inbox.currentFolderGlyph) },
                               action: {
                if inbox.offersCompose { TextButton(label: appearance.text("mail.action.compose")) { inbox.compose() } }
            })
        }
    }

    private func loadingText(_ progress: SyncProgress?) -> Text {
        guard let progress else { return appearance.text("mail.list.loading") }
        let line = appearance.format("mail.list.progress", String(progress.done), String(progress.total))
        return Text(verbatim: appearance.string("mail.list.loading") + "\n" + line)
    }

    private var emptyKey: String {
        guard let role = inbox.currentFolder?.role, role != .other, role != .outbox else { return "mail.empty.label" }
        return "mail.empty." + role.rawValue
    }

    private func failedText(_ last: Date?) -> Text {
        guard let last else { return appearance.text("mail.list.failed.text") }
        let now = inbox.now
        let relative = Self.relative.localizedString(for: min(last, now.addingTimeInterval(-1)), relativeTo: now)
        return Text(verbatim: appearance.string("mail.list.failed.text") + " " + appearance.format("mail.list.failed.last", relative))
    }
}
