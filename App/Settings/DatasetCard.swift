import AppKit
import Chrome
import Core
import Design
import Hub
import Stash
import SwiftUI

struct DatasetCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    let area: String
    let shelf: DatasetShelf
    let dataset: Dataset
    let packs: [PackInfo]
    var disconnecting = false
    @State private var draft = ""
    @State private var profiling = false

    private var current: Bool { dataset.id == shelf.currentID }

    private var active: [String] { shelf.packs(of: dataset.id) }

    var body: some View {
        let source = shelf.source(of: dataset.id)
        let link = shelf.link(of: dataset.id)
        VStack(spacing: 0) {
            FieldRow(label: appearance.text("settings.datasets.name"), sub: current ? appearance.text("settings.datasets.current") : nil,
                     line: false) {
                ValueField(text: $draft, labelKey: "settings.datasets.name", prompt: Text(verbatim: dataset.name)) {
                    shelf.rename(dataset.id, to: draft)
                    draft = shelf.datasets.first { $0.id == dataset.id }?.name ?? draft
                }
            }
            .onAppear { draft = dataset.name }
            .onChange(of: dataset.name) { _, name in draft = name }
            BlockHead(key: "settings.datasets.source")
            if let link {
                LinkStateRows(face: face(link))
                if disconnecting { DisconnectNotice(name: link.title, uses: context.datasetUses(area: area, appearance: appearance)) }
            }
            if let folder = dataset.folder {
                DatasetFolderRows(shelf: shelf, id: dataset.id, folder: folder)
            } else if shelf.isMirrored(dataset.id) || shelf.needsFolder(dataset.id) {
                DatasetSourceRows(shelf: shelf, id: dataset.id)
            }
            if !dataset.isFolder, !shelf.isMirrored(dataset.id) {
                FieldRow(label: appearance.text("settings.datasets.source")) {
                    SettingsValue(text: Text(verbatim: source.map(line) ?? appearance.string("settings.datasets.source.none")),
                                  tone: source == nil ? \.inkTertiary : \.inkSecondary)
                }
            }
            if let source {
                FieldRow(label: appearance.text("settings.datasets.profile"),
                         sub: Text(verbatim: appearance.format("settings.datasets.profile.columns", Format.number(source.columns)))) {
                    TextButton(label: appearance.text("settings.datasets.profile.view"), kind: .neutral) { profiling = true }
                }
                .sheet(isPresented: $profiling) {
                    SourceProfileEditor(shelf: shelf, id: dataset.id) { profiling = false }
                }
            }
            if !dataset.isFolder {
                FieldRow(label: appearance.text("settings.datasets.images"), line: false) {
                    SettingsValue(text: Text(verbatim: shelf.folders(for: dataset).images.lastPathComponent), truncation: .middle)
                    FinderButton { reveal(shelf.folders(for: dataset).images) }
                }
            }
            CameraRow()
            if !packs.isEmpty {
                BlockHead(key: "settings.packs.head")
                ForEach(packs) { pack in
                    FieldRow(label: Text(verbatim: pack.title)) {
                        ToggleSwitch(isOn: Binding(get: { on(pack) }, set: { shelf.setPack(pack.id, active: $0, in: dataset.id) }),
                                     labelKey: "settings.datasets.pack.toggle")
                    }
                }
                FieldRow(label: appearance.text("settings.datasets.check"), line: false) {
                    SettingsValue(text: checks)
                }
            }
            if let link {
                SupplyBlock(rows: [supply(link)])
                FieldRow(label: appearance.text("settings.datasets.fingerprint"), sub: appearance.text("settings.datasets.fingerprint.sub")) {
                    SettingsValue(text: Text(verbatim: shelf.checkpoint(of: dataset.id).fingerprint ?? appearance.string(SettingsKeys.valueEmpty)),
                                  tone: \.inkTertiary, compact: true)
                }
                if link.kind == FolderSourceStore.kind {
                    FieldRow(label: appearance.text("settings.datasets.cache"), sub: appearance.text("settings.datasets.cache.sub"), line: false) {
                        TextButton(label: appearance.text("settings.datasets.cache.rebuild"), kind: .neutral) { shelf.rebuild(dataset.id) }
                    }
                } else {
                    DatasetLinkRows(shelf: shelf, id: dataset.id, link: link)
                }
                UsedByBlock(uses: context.datasetUses(area: area, appearance: appearance))
            } else if source != nil {
                BlockHead(key: "settings.datasets.link.cadence")
                FieldRow(label: appearance.text("settings.datasets.cadence"), line: false) {
                    SettingsValue(text: appearance.text("settings.datasets.sync.manual"))
                }
            }
        }
    }

    private func on(_ pack: PackInfo) -> Bool {
        active.contains { $0.caseInsensitiveCompare(pack.id) == .orderedSame }
    }

    private var checks: Text {
        let rules = packs.filter(on).reduce(0) { $0 + $1.rules }
        guard rules > 0 else { return appearance.text("settings.datasets.check.none") }
        return Text(verbatim: appearance.format("settings.datasets.check.count", Format.number(rules)))
    }

    private func line(_ source: DatasetSource) -> String {
        var parts = [source.name]
        if !source.table.isEmpty, source.table != source.name { parts.append(source.table) }
        if let read = source.read { parts.append(SettingsDates.day(read, appearance: appearance)) }
        return parts.filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
    }

    private var lastSync: Text {
        guard let last = shelf.checkpoint(of: dataset.id).lastPull else { return appearance.text(ConnectorWords.syncNever) }
        return Text(verbatim: appearance.format(ConnectorWords.syncLast, SettingsDates.relative(last, appearance: appearance)))
    }

    private func face(_ link: DatasetLink) -> LinkFace {
        let status = shelf.status[dataset.id]
        let state: LinkState = switch status {
        case .pulling?: .working
        case .failed?, .offline?, .waiting?: .failed
        default: .connected
        }
        let id = dataset.id
        if case .failed(.notConnected, _)? = status {
            return LinkFace(state: state, line: lastSync, reason: status?.hint(appearance), fixKey: ConnectorWords.toConnection,
                            fix: { [context] in context.state.show(.service(link.kind)) })
        }
        let line: Text = switch status {
        case .ready?, .applied?: status?.hint(appearance).map { Text(verbatim: $0) } ?? lastSync
        default: lastSync
        }
        return LinkFace(state: state, line: line, reason: status?.hint(appearance), fixKey: ConnectorWords.syncNow,
                        fix: { [shelf] in Task { await shelf.pull(id) } })
    }

    private func supply(_ link: DatasetLink) -> SupplyRow {
        let id = dataset.id
        let running = shelf.status[id]?.isPulling ?? false
        let label = Text(verbatim: link.tableName.isEmpty ? link.kindTitle : link.tableName)
        guard link.kind != FolderSourceStore.kind else {
            return SupplyRow(id: id, label: label, sub: running ? appearance.text(ConnectorWords.syncing) : lastSync,
                             fixed: appearance.text(CadenceChoice.automatic.key))
        }
        var row = SupplyRow(id: id, label: label, sub: running ? appearance.text(ConnectorWords.syncing) : lastSync,
                            cadence: CadenceChoice(link.cadence) ?? .manual, cadences: DatasetLink.choices, running: running)
        row.pick = { [shelf] choice in shelf.setCadence(id, choice.cadence) }
        row.syncNow = { [shelf] in Task { await shelf.pull(id) } }
        return row
    }

    private func reveal(_ folder: URL) {
        let shown = FileManager.default.fileExists(atPath: folder.path) ? folder : folder.deletingLastPathComponent()
        NSWorkspace.shared.activateFileViewerSelecting([shown])
    }
}

struct DatasetSourceRows: View {
    @Environment(\.appearance) private var appearance
    let shelf: DatasetShelf
    let id: String

    var body: some View {
        if let folder = shelf.sourceFolder(of: id) {
            FieldRow(label: appearance.text("settings.datasets.folder"), sub: appearance.text("settings.datasets.folderSource.sub")) {
                SettingsValue(text: Text(verbatim: (folder.path as NSString).abbreviatingWithTildeInPath), truncation: .middle)
                FinderButton { NSWorkspace.shared.activateFileViewerSelecting([folder]) }
            }
        } else {
            FieldRow(label: appearance.text("settings.datasets.folder"), sub: shelf.hint(id).map { Text(verbatim: $0) }) {
                SettingsValue(text: appearance.text("settings.datasets.folderSource.none"), tone: \.inkTertiary)
                TextButton(label: appearance.text("settings.datasets.folderSource.adopt"), kind: .neutral) { shelf.migrate(id) }
            }
        }
    }
}

struct CameraRow: View {
    @Environment(\.appearance) private var appearance
    @State private var access = CameraController.access

    var body: some View {
        FieldRow(label: appearance.text("settings.datasets.camera"), sub: appearance.text("settings.datasets.camera.sub"), line: false) {
            SettingsValue(text: appearance.text(access.key), tone: access == .granted ? \.inkSecondary : \.inkTertiary)
            if access == .undecided {
                TextButton(label: appearance.text("settings.datasets.camera.ask"), kind: .neutral) {
                    Task { access = await CameraController.requestAccess() }
                }
            }
            TextButton(label: appearance.text("settings.datasets.camera.open"), kind: .neutral) {
                if let url = CameraController.privacySettings { NSWorkspace.shared.open(url) }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            access = CameraController.access
        }
    }
}

struct FinderButton: View {
    @Environment(\.appearance) private var appearance
    let action: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            TextButton(label: appearance.text("settings.finder"), kind: .neutral, action: action)
            SymbolButton(help: appearance.string("settings.finder"), glyph: .folder, action: action)
        }
    }
}

struct DatasetFolderRows: View {
    @Environment(\.appearance) private var appearance
    let shelf: DatasetShelf
    let id: String
    let folder: DatasetFolder
    @State private var sidecar = ""

    var body: some View {
        let unreachable = shelf.openedMedia(of: id)?.unreachable ?? false
        FieldRow(label: appearance.text("settings.datasets.folder"),
                 sub: unreachable ? appearance.text("settings.datasets.folder.unreachable") : nil) {
            SettingsValue(text: Text(verbatim: (folder.path as NSString).abbreviatingWithTildeInPath), tone: unreachable ? \.inkTertiary : \.inkSecondary,
                          truncation: .middle)
            FinderButton {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: folder.path)])
            }
            TextButton(label: appearance.text("settings.datasets.folder.change"), kind: .neutral) {
                if let url = MediaFolderPicker.pick(appearance) { shelf.reconnect(id, folder: url) }
            }
        }
        FieldRow(label: appearance.text("settings.datasets.sidecar"), sub: appearance.text("settings.datasets.sidecar.sub")) {
            ValueField(text: $sidecar, labelKey: "settings.datasets.sidecar", prompt: Text(verbatim: DatasetFolder.sidecarDefault), fit: .middle) {
                shelf.setSidecar(id, sidecar.isEmpty ? DatasetFolder.sidecarDefault : sidecar)
                sidecar = shelf.datasets.first { $0.id == id }?.folder?.sidecar ?? sidecar
            }
        }
        .onAppear { sidecar = folder.sidecar }
        .onChange(of: folder.sidecar) { _, name in sidecar = name }
    }
}
