import Hub
import Stash

extension AppSession {
    static func equip(_ shelf: DatasetShelf, assembly: Assembly) {
        shelf.sourcePorts = { assembly.shelf.datasetPorts() }
        shelf.use(gait: assembly.settings.gait)
        shelf.refreshPacks()
        shelf.mirrorSources()
    }
}
