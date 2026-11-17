import Hub
import Stash

extension AppSession {
    func openAreaCard(_ id: String) {
        areas.focus = id
        settings.select(.areas, showing: SettingsSection.datasets.rawValue)
        desk.select("settings")
    }

    static func equip(_ shelf: StashShelf, assembly: Assembly) {
        shelf.sourcePorts = { assembly.shelf.datasetPorts() }
        shelf.use(gait: assembly.settings.gait(shelf.space.id))
        shelf.refreshPacks()
    }
}
