import Hub
import Stash

extension AppSession {
    func openAreaCard(_ id: String) {
        settings.show(.area(id))
        desk.select("settings")
    }

    static func equip(_ shelf: StashShelf, assembly: Assembly) {
        shelf.sourcePorts = { assembly.shelf.datasetPorts() }
        shelf.use(gait: assembly.settings.gait)
        shelf.refreshPacks()
    }
}
