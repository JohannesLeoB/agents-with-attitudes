import AppKit
import Chrome
import Core
import Design
import Hub
import Observation
import Stash
import SwiftUI

struct DataFlowCard: View {
    @Environment(\.appearance) private var appearance
    let feed: DataFlowFeed
    let areas: AreaBoard
    @State private var shown = DataFlowStore.page

    var body: some View {
        let entries = feed.shown
        let undone = feed.undone
        let choices: [String?] = [nil] + feed.connectors.map(Optional.some)
        VStack(spacing: 0) {
            FieldRow(label: appearance.text("settings.flows.connector"), line: !entries.isEmpty) {
                ChoiceButton(label: Text(verbatim: Self.connector(feed.connector, appearance: appearance))) {
                    choices.map { choice in
                        .row(MenuItem(id: choice ?? "all", label: Text(verbatim: Self.connector(choice, appearance: appearance)),
                                      check: choice == feed.connector ? appearance.text(SettingsKeys.menuCheck) : nil) {
                            feed.connector = choice
                            shown = DataFlowStore.page
                        })
                    }
                }
            }
            if entries.isEmpty {
                BlockNote(text: appearance.text("settings.flows.none"))
            }
            ForEach(Array(entries.prefix(shown).enumerated()), id: \.element.id) { index, entry in
                FieldRow(label: Text(verbatim: title(entry)), sub: Text(verbatim: line(entry)),
                         line: index < min(shown, entries.count) - 1 || entries.count > shown) {
                    trailing(entry, undone: undone.contains(entry.id))
                }
            }
            if entries.count > shown {
                FieldRow(label: Text(verbatim: appearance.format("settings.flows.hidden", Format.number(entries.count - shown))), line: false) {
                    TextButton(label: appearance.text("settings.flows.more"), kind: .neutral) { shown += DataFlowStore.page }
                }
            }
        }
        .onAppear { feed.load() }
    }

    @ViewBuilder
    private func trailing(_ entry: DataFlowEntry, undone: Bool) -> some View {
        if let error = entry.error {
            ValueText(text: Text(verbatim: error), tone: \.signal, truncation: .middle)
        } else if undone {
            ValueText(text: appearance.text("settings.flows.undone"), tone: \.inkTertiary)
        } else if entry.undoable, let shelf = shelf(of: entry) {
            TextButton(label: appearance.text("shell.action.undo"), kind: .neutral) {
                if shelf.undoWrite(entry) { feed.load() }
            }
        }
    }

    private func shelf(of entry: DataFlowEntry) -> DatasetShelf? {
        guard let space = entry.thing.split(separator: "/").first else { return nil }
        return areas.shelves[String(space)]
    }

    private func title(_ entry: DataFlowEntry) -> String {
        [entry.name, appearance.string(DataFlowAction(rawValue: entry.action)?.key ?? entry.action)].joined(separator: " \u{00B7} ")
    }

    private func line(_ entry: DataFlowEntry) -> String {
        [SyncStatus.clock(entry.at), Self.connector(entry.connector, appearance: appearance),
         appearance.format("settings.flows.counts", Format.number(entry.read), Format.number(entry.written), Format.number(entry.millis))]
            .joined(separator: " \u{00B7} ")
    }

    static func connector(_ id: String?, appearance: Appearance) -> String {
        guard let id else { return appearance.string("settings.flows.connector.all") }
        switch id {
        case FolderSourceStore.kind: return appearance.string("settings.flows.connector.folder")
        case AirtableDatasetAdapter.kind: return appearance.string("settings.flows.connector.airtable")
        default: return ConnectorCatalogStore.standard.info(forProvider: id).map { appearance.string($0.nameKey) } ?? id
        }
    }

    @MainActor
    static func summary(_ feed: DataFlowFeed, appearance: Appearance) -> String {
        let failures = feed.open
        return failures > 0 ? appearance.format("settings.flows.failures", Format.number(failures)) : ""
    }
}

@MainActor
@Observable
final class DataFlowFeed {
    private(set) var entries: [DataFlowEntry] = []
    var connector: String?
    @ObservationIgnored private var token: NSObjectProtocol?
    @ObservationIgnored private var loading: Task<Void, Never>?

    init() {
        token = NotificationCenter.default.addObserver(forName: DataFlowStore.recorded, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.load() }
        }
        load()
    }

    var connectors: [String] { Set(entries.map(\.connector)).sorted() }

    var shown: [DataFlowEntry] {
        let picked = connector.map { wanted in entries.filter { $0.connector == wanted } } ?? entries
        return picked.filter(\.failed) + picked.filter { !$0.failed }
    }

    var undone: Set<String> { Set(entries.compactMap(\.undoes)) }

    var open: Int {
        var seen = Set<String>()
        return entries.filter { seen.insert($0.connector + "|" + $0.thing).inserted && $0.failed }.count
    }

    func load() {
        loading?.cancel()
        loading = Task { [weak self] in
            let read = await Task.detached(priority: .utility) { DataFlowStore.shared.entries() }.value
            guard !Task.isCancelled else { return }
            self?.entries = read
        }
    }

    func reveal() {
        let folder = DataFlowStore.shared.folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }
}
