import AppKit
import Chrome
import Core
import Hub
import Observation
import SwiftUI

struct PlacesCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext

    private var earth: EarthPlace { context.earth }

    var body: some View {
        VStack(spacing: 0) {
            BlockNote(text: appearance.text("settings.places.note"))
            LinkStateRows(face: LinkFace(state: earth.state, reason: appearance.string("settings.places.missing"),
                                         fixKey: ConnectorWords.folderConnect, fix: { earth.choose(state: context.state) }))
            FieldRow(label: appearance.text("settings.places.earth"), sub: Text(verbatim: earth.folder.path)) {
                SettingsValue(text: Text(verbatim: earth.folder.lastPathComponent), tone: \.inkSecondary)
            }
            SupplyBlock(rows: [SupplyRow(id: "earth.files", label: appearance.text("settings.socket.files"), sub: nil,
                                         fixed: appearance.text(CadenceChoice.manual.key))])
            UsedByBlock(uses: context.earthUses(appearance: appearance))
        }
    }
}

@MainActor
@Observable
final class EarthPlace {
    private(set) var folder = EarthFolderStore.folder()
    private(set) var reachable = true

    init() {
        reachable = Self.exists(folder)
    }

    var state: LinkState { reachable ? .connected : .failed }

    func choose(state: SettingsState) {
        guard let url = FolderSchemeCard.pickFolder(from: folder) else { return }
        EarthFolderStore.choose(url)
        folder = url
        reachable = Self.exists(url)
        state.notify("settings.toast.earthChosen", name: url.lastPathComponent)
    }

    func check(state: SettingsState) {
        reachable = Self.exists(folder)
        if reachable { state.notify(ConnectorWords.checked) } else { state.notify("settings.places.missing", failed: true) }
    }

    func reveal() {
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }

    private static func exists(_ folder: URL) -> Bool {
        var directory: ObjCBool = false
        return FileManager.default.fileExists(atPath: folder.path, isDirectory: &directory) && directory.boolValue
    }
}
