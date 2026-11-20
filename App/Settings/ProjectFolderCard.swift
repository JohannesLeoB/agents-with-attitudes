import AppKit
import Chrome
import Core
import Design
import Google
import Hub
import Project
import SwiftUI

struct ProjectFolderCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext

    private var folders: FolderConnectorState { context.folders }

    private var driveConnector: Connector? {
        context.readings.first { $0.info.id == ProjectFolderCard.driveService && $0.state != .notConnected }?
            .connectors.first { $0.capabilities.contains(.files) }
    }

    static let driveService = "google"

    var disconnecting = false

    var body: some View {
        let uses = context.folderUses(appearance: appearance)
        VStack(spacing: 0) {
            LinkStateRows(face: LinkFace(state: folders.linkState, reason: appearance.string("projects.folder.state.unreachable"),
                                         fixKey: "settings.projectFolder.choose", fix: { Self.choose(folders: folders, state: context.state) }))
            if disconnecting {
                DisconnectNotice(name: folders.root?.lastPathComponent ?? appearance.string("settings.section.projectFolder"), uses: uses)
            }
            FieldRow(label: appearance.text("settings.projectFolder.mac"),
                     sub: folders.root.map { Text(verbatim: ($0.path as NSString).abbreviatingWithTildeInPath) }, line: false, subFit: .middle) {
                ProjectRootValue(folders: folders)
            }
            FieldRow(label: appearance.text("settings.draws.projects"), sub: appearance.text("settings.draws.projects.sub"), line: false) {
                ToggleSwitch(isOn: Binding(get: { context.state.drawsProjects }, set: { context.state.setDrawsProjects($0) }),
                             labelKey: "settings.draws.projects")
            }
            BlockHead(key: "settings.projectFolder.drive")
            if let connector = driveConnector {
                DriveRootRow(context: context, connector: connector)
            } else {
                FieldRow(label: appearance.text("settings.projectFolder.drive.folder"), line: false) {
                    ValueText(text: appearance.text("settings.projectFolder.drive.none"), tone: \.inkTertiary)
                    TextButton(label: appearance.text("settings.mailbox.connection"), kind: .neutral) {
                        context.state.show(.service(ProjectFolderCard.driveService))
                    }
                }
            }
            SupplyBlock(rows: [supply])
            UsedByBlock(uses: uses)
        }
    }

    private var supply: SupplyRow {
        let on = folders.connected || folders.unreachable
        let sub: Text? = if !on {
            appearance.text("settings.socket.off")
        } else if folders.unreachable {
            appearance.text("projects.folder.state.unreachable")
        } else {
            nil
        }
        var row = SupplyRow(id: "folder.projects", label: appearance.text("settings.socket.projects"), sub: sub, on: on, switchable: true,
                            fixed: appearance.text(CadenceChoice.manual.key))
        row.turn = { [context] on in
            if on { Self.choose(folders: context.folders, state: context.state) } else { context.ask.command = .forgetRoot }
        }
        return row
    }

    static func check(folders: FolderConnectorState, state: SettingsState) {
        if folders.recheck() { state.notify("settings.check.ok.title") } else { state.notify("projects.folder.state.unreachable", failed: true) }
    }

    static func choose(folders: FolderConnectorState, state: SettingsState) {
        guard let url = FolderSchemeCard.pickFolder() else { return }
        if folders.choose(url) {
            state.notify("projects.folder.chosen", name: url.lastPathComponent)
        } else {
            state.failed()
        }
    }

    static func forget(folders: FolderConnectorState, state: SettingsState) {
        FolderSchemeCard.report(folders.forget(), state: state)
    }
}

@MainActor
func driveRootName(_ root: DriveRoot, _ appearance: Appearance) -> String {
    root.name.isEmpty ? appearance.format("settings.folders.projects.configured", DriveConfigStore.fileName) : root.name
}

struct DriveRootRow: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    let connector: Connector
    @State private var root: DriveRoot?
    @State private var drives: [FileFolder] = []
    @State private var unlisted: String?
    @State private var anchor = AnchorBox()

    var body: some View {
        FieldRow(label: appearance.text("settings.projectFolder.drive.folder"), line: false) {
            ChoiceButton(label: root.map { Text(verbatim: driveRootName($0, appearance)) } ?? appearance.text("settings.value.choose"),
                         entries: { driveEntries }, anchor: anchor)
        }
        .task(id: connector.id) {
            root = context.roots.current()
            do {
                drives = try await port()?.drives() ?? []
                unlisted = nil
            } catch {
                drives = []
                unlisted = error.localizedDescription
                Log.failure("DrivesUnlisted", detail: String(describing: error))
            }
        }
    }

    private var driveEntries: [MenuEntry] {
        var result: [MenuEntry] = [.head(id: "drive.head", label: appearance.text("settings.projectRoot.drive"))]
        if let unlisted {
            result.append(.head(id: "drive.failed", label: Text(verbatim: appearance.format(SettingsState.failedKey, unlisted))))
        } else if drives.isEmpty {
            result.append(.head(id: "drive.none", label: appearance.text("settings.root.none")))
        }
        for drive in drives {
            result.append(.row(MenuItem(id: drive.id, label: Text(verbatim: name(of: drive))) { open(drive) }))
        }
        return result
    }

    private func name(of drive: FileFolder) -> String {
        drive.id == FileFolder.ownDrive ? appearance.string("settings.root.drive") : drive.name
    }

    private func open(_ drive: FileFolder) {
        Task {
            let folders: [FileEntry]
            do { folders = try await listing(drive.id) } catch {
                Log.failure("FoldersUnlisted", detail: String(describing: error))
                context.state.fail(error.localizedDescription)
                return
            }
            var result: [MenuEntry] = [.head(id: "root.head", label: Text(verbatim: name(of: drive)))]
            if folders.isEmpty {
                result.append(.head(id: "root.none", label: appearance.text("settings.root.none")))
            }
            for folder in folders {
                result.append(.row(MenuItem(id: folder.id, label: Text(verbatim: folder.name),
                                            checked: folder.id == root?.id) {
                    choose(folder, in: drive)
                }))
            }
            anchor.showMenu(result)
        }
    }

    private func port() -> (any FilesPort)? {
        try? context.access.port((any FilesPort).self, for: connector.id)
    }

    private func listing(_ folderID: String) async throws -> [FileEntry] {
        let all = try await port()?.files(in: folderID) ?? []
        return all.filter(\.isFolder).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func choose(_ folder: FileEntry, in drive: FileFolder) {
        let label = appearance.format("settings.projectRoot.path", name(of: drive), folder.name)
        let chosen = DriveRoot(id: folder.id, name: label)
        do {
            try context.roots.choose(chosen)
        } catch {
            context.state.fail(error.localizedDescription)
            return
        }
        root = chosen
        context.state.notify("settings.toast.rootChosen", name: label)
    }
}
