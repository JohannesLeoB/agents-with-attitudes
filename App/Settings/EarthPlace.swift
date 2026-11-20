import AppKit
import Assistant
import Chrome
import Core
import Hub
import Observation
import SwiftUI

@MainActor
@Observable
final class EarthPlace {
    private(set) var folder = EarthFolderStore.folder()
    @ObservationIgnored private let changed: () -> Void

    init(changed: @escaping () -> Void) {
        self.changed = changed
    }

    var reachable: Bool { Self.exists(folder) }

    var state: LinkState { reachable ? .connected : .failed }

    func choose(state: SettingsState) {
        guard let url = FolderSchemeCard.pickFolder(from: folder) else { return }
        EarthFolderStore.choose(url)
        folder = url
        changed()
        state.notify("settings.toast.earthChosen", name: url.lastPathComponent)
    }

    func check(state: SettingsState) {
        if reachable { state.notify("settings.check.ok.title") } else { state.notify("settings.places.missing", failed: true) }
    }

    func reveal() {
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }

    private static func exists(_ folder: URL) -> Bool {
        var directory: ObjCBool = false
        return FileManager.default.fileExists(atPath: folder.path, isDirectory: &directory) && directory.boolValue
    }
}
