import Foundation
import SwiftData

public struct StashEntry: Sendable, Hashable {
    public let dataset: String
    public let datasetName: String
    public let position: Int
    public let name: String
    public let group: String
    public let width: Double?
    public let height: Double?
    public let depth: Double?
    public let image: URL?
    public let extras: [String: String]

    public func extra(_ column: String) -> String {
        extras[column] ?? extras.first { $0.key.lowercased() == column.lowercased() }?.value ?? ""
    }
}

extension StashShelf {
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
