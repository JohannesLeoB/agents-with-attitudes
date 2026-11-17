import Hub
import Project
import Stash

extension AppSession {
    static func equip(_ shelf: DatasetShelf, assembly: Assembly) {
        shelf.sourcePorts = { assembly.shelf.datasetPorts() }
        shelf.projectReferences = {
            assembly.projects.projects.filter { !$0.facts.archived }.map { ProjectReference(id: $0.id, number: $0.number, title: $0.title) }
        }
        shelf.use(gait: assembly.settings.gait)
        shelf.refreshPacks()
        shelf.mirrorSources()
    }
}
