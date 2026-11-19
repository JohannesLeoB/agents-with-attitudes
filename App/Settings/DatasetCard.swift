import AppKit
import Chrome
import Core
import Design
import Stash
import SwiftUI

struct DatasetCard: View {
    @Environment(\.appearance) private var appearance
    let shelf: DatasetShelf
    let dataset: Dataset
    let packs: [PackInfo]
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
                BlockHead(key: "settings.datasets.link.cadence")
                FieldRow(label: appearance.text("settings.row.state"), sub: Text(verbatim: link.title)) {
                    SettingsValue(text: Text(verbatim: state))
                }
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

    private var state: String {
        let status = shelf.status[dataset.id]
        if case .idle(let last) = status, let last { return appearance.format("settings.datasets.link.last", SyncStatus.clock(last)) }
        if let hint = status?.hint(appearance) { return hint }
        guard let last = shelf.checkpoint(of: dataset.id).lastPull else { return appearance.string("settings.datasets.link.never") }
        return appearance.format("settings.datasets.link.last", SyncStatus.clock(last))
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
