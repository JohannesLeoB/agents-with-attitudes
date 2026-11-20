import Draws
import Foundation
import Stash

enum DrawsLibrary {
    @MainActor
    static func cabinets(_ shelf: DatasetShelf?, words: CabinetWords) -> [LibraryCabinet] {
        guard let shelf, !words.pack.isEmpty else { return [] }
        return shelf.entries(withPack: words.pack).compactMap { entry in
            let code = CabinetWords.code(entry.extra(words.column("code")))
            guard !code.isEmpty else { return nil }
            let appliance = entry.extra(words.column("appliance"))
            return LibraryCabinet(id: entry.dataset + "/" + String(entry.position), name: entry.name, code: code, groupName: entry.group,
                           mount: words.mount(entry.group), width: entry.width.map { Int($0.rounded()) }, height: entry.height.map { Int($0.rounded()) },
                           depth: entry.depth.map { Int($0.rounded()) }, fronts: words.fronts(entry.extra(words.column("fronts"))),
                           appliance: appliance, library: entry.datasetName,
                           group: words.group(kind: entry.group, code: code, appliance: appliance))
        }
    }

    static func layers(_ pack: String) -> [Data] {
        guard !pack.isEmpty else { return [] }
        return PackStore.packs().first { $0.named(pack) }?.layers() ?? []
    }
}
