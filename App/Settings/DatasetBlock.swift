import AppKit
import Chrome
import Core
import Design
import Stash
import SwiftUI

struct DatasetBlock: View {
    @Environment(\.appearance) private var appearance
    let shelf: StashShelf
    let dataset: StashDataset
    let packs: [PackInfo]
    @State private var draft = ""
    @State private var profiling = false

    private var current: Bool { dataset.id == shelf.currentID }

    private var first: Bool { dataset.id == shelf.space.first.id }

    private var active: [String] { shelf.packs(of: dataset.id) }

    var body: some View {
        let source = shelf.source(of: dataset.id)
        let link = shelf.link(of: dataset.id)
        FieldRow(label: Text(verbatim: dataset.mark), sub: sub(link)) {
            ValueField(text: $draft, labelKey: "settings.datasets.name", prompt: Text(verbatim: dataset.name)) {
                shelf.rename(dataset.id, to: draft)
                draft = shelf.datasets.first { $0.id == dataset.id }?.name ?? draft
            }
            if !current {
                TextButton(label: appearance.text("settings.datasets.open"), kind: .neutral) { shelf.choose(dataset.id) }
            }
        }
        .onAppear { draft = dataset.name }
        .onChange(of: dataset.name) { _, name in draft = name }
        if let folder = dataset.folder {
            DatasetFolderRows(shelf: shelf, id: dataset.id, folder: folder)
        } else {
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
        ForEach(packs) { pack in
            FieldRow(label: Text(verbatim: appearance.format("settings.datasets.pack", pack.title))) {
                ToggleSwitch(isOn: Binding(get: { on(pack) }, set: { shelf.setPack(pack.id, active: $0, in: dataset.id) }),
                             labelKey: "settings.datasets.pack.toggle")
            }
        }
        if !packs.isEmpty {
            FieldRow(label: appearance.text("settings.datasets.check")) {
                SettingsValue(text: checks)
            }
        }
        if !dataset.isFolder {
            FieldRow(label: appearance.text("settings.datasets.images")) {
                SettingsValue(text: Text(verbatim: shelf.imagesFolder(of: dataset.id).lastPathComponent))
                TextButton(label: appearance.text("settings.finder"), kind: .neutral) { reveal(shelf.imagesFolder(of: dataset.id)) }
            }
        }
        if let link {
            DatasetLinkRows(shelf: shelf, id: dataset.id, link: link)
        } else if source != nil {
            FieldRow(label: appearance.text("settings.datasets.link.cadence")) {
                SettingsValue(text: appearance.text("settings.datasets.sync.manual"))
            }
        }
        if !first {
            FieldRow(label: appearance.text("settings.datasets.removeRow")) {
                ConfirmPill(
                    label: appearance.text("settings.datasets.remove"),
                    question: appearance.text(dataset.isFolder ? "settings.datasets.remove.folderQuestion" : "settings.datasets.remove.question"),
                    yes: appearance.text("settings.datasets.remove"),
                    no: appearance.text("confirm.no"),
                    holdHint: Text(verbatim: appearance.format("settings.confirm.hold", appearance.string("settings.datasets.remove"))),
                    showsProgress: false,
                    onYes: { shelf.remove(dataset.id) }
                )
                .rowPill()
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

    private func sub(_ link: DatasetLink?) -> Text? {
        var parts: [String] = []
        if current { parts.append(appearance.string("settings.datasets.current")) }
        if let link { parts.append(link.title + " \u{00B7} " + state) }
        return parts.isEmpty ? nil : Text(verbatim: parts.joined(separator: " \u{00B7} "))
    }

    private var state: String {
        let status = shelf.status[dataset.id]
        if case .idle(let last) = status, let last { return appearance.format("settings.datasets.link.last", SyncStatus.clock(last)) }
        if let hint = status?.hint(appearance) { return hint }
        guard let last = shelf.stand(of: dataset.id).lastPull else { return appearance.string("settings.datasets.link.never") }
        return appearance.format("settings.datasets.link.last", SyncStatus.clock(last))
    }

    private func reveal(_ folder: URL) {
        let shown = FileManager.default.fileExists(atPath: folder.path) ? folder : folder.deletingLastPathComponent()
        NSWorkspace.shared.activateFileViewerSelecting([shown])
    }
}

struct DatasetFolderRows: View {
    @Environment(\.appearance) private var appearance
    let shelf: StashShelf
    let id: String
    let folder: DatasetFolder
    @State private var sidecar = ""

    var body: some View {
        let unreachable = shelf.openedMedia(of: id)?.unreachable ?? false
        FieldRow(label: appearance.text("settings.datasets.folder"),
                 sub: unreachable ? appearance.text("settings.datasets.folder.unreachable") : nil) {
            SettingsValue(text: Text(verbatim: folder.path), tone: unreachable ? \.inkTertiary : \.inkSecondary)
            TextButton(label: appearance.text("settings.finder"), kind: .neutral) {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: folder.path)])
            }
            TextButton(label: appearance.text("settings.datasets.folder.change"), kind: .neutral) {
                if let url = MediaFolderPicker.pick(appearance) { shelf.reconnect(id, folder: url) }
            }
        }
        FieldRow(label: appearance.text("settings.datasets.sidecar"), sub: appearance.text("settings.datasets.sidecar.sub")) {
            ValueField(text: $sidecar, labelKey: "settings.datasets.sidecar", prompt: Text(verbatim: DatasetFolder.sidecarDefault)) {
                shelf.setSidecar(id, sidecar.isEmpty ? DatasetFolder.sidecarDefault : sidecar)
                sidecar = shelf.datasets.first { $0.id == id }?.folder?.sidecar ?? sidecar
            }
        }
        .onAppear { sidecar = folder.sidecar }
        .onChange(of: folder.sidecar) { _, name in sidecar = name }
    }
}
