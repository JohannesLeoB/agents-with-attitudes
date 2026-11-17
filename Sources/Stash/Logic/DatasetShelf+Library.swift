import Foundation
import SwiftData

extension DatasetShelf {
    public func entries(withPack pack: String) -> [StashEntry] {
        let wanted = pack.lowercased()
        return datasets.filter { $0.packs.contains { $0.lowercased() == wanted } }.flatMap { dataset -> [StashEntry] in
            guard let host = try? host(for: dataset.id) else { return [] }
            let folder = imagesFolder(of: dataset.id)
            let items = (try? host.context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.position)]))) ?? []
            return items.map { item in
                StashEntry(dataset: dataset.id, datasetName: dataset.name, position: item.position, name: item.name, group: item.mainCategory,
                           width: item.widthMM, height: item.heightMM, depth: item.depthMM,
                           image: item.imageFile.isEmpty ? nil : folder.appendingPathComponent(item.imageFile), extras: item.extraFields)
            }
        }
    }
}
