import AppKit
import Chrome
import Core
import Hub
import Observation
import SwiftUI

struct PlacesCard: View {
    @Environment(\.appearance) private var appearance
    let earth: EarthPlace

    var body: some View {
        VStack(spacing: 0) {
            BlockNote(text: appearance.text("settings.places.note"))
            FieldRow(label: appearance.text("settings.places.earth"), sub: Text(verbatim: earth.folder.path), line: false) {
                SettingsValue(text: Text(verbatim: earth.folder.lastPathComponent), tone: \.inkSecondary)
            }
        }
    }
}

@MainActor
@Observable
final class EarthPlace {
    private(set) var folder = EarthFolderStore.folder()

    func choose(state: SettingsState) {
        guard let url = FolderSchemeCard.pickFolder(from: folder) else { return }
        EarthFolderStore.choose(url)
        folder = url
        state.notify("settings.toast.earthChosen", name: url.lastPathComponent)
    }

    func reveal() {
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }
}
