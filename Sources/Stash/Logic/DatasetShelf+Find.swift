import Core
import Foundation
import SwiftData

extension DatasetShelf {
    public func findItems(_ text: String, limit: Int) -> [StashFind] {
        let tokens = SearchEngine.splitTokens(text)
        guard let first = tokens.first else { return [] }
        var found: [StashFind] = []
        for dataset in datasets where dataset.folder == nil && found.count < limit {
            guard let host = try? host(for: dataset.id) else { continue }
            for item in Self.candidatesOutsideFieldTable(first, in: host.context) where SearchEngine.matches(item, tokens: tokens) {
                found.append(StashFind(dataset: dataset.id, datasetName: dataset.name, position: item.position,
                                       title: item.name.isEmpty ? item.sku : item.name, meta: item.sku,
                                       line: Format.join([item.manufacturer, item.modelType, item.container, dataset.name])))
                if found.count == limit { break }
            }
        }
        return found
    }

    public func findMedia(_ text: String, limit: Int) -> [StashFind] {
        var found: [StashFind] = []
        for dataset in datasets where dataset.folder != nil && found.count < limit {
            guard let state = media[dataset.id] else { continue }
            for file in state.find(text, limit: limit - found.count) {
                found.append(StashFind(dataset: dataset.id, datasetName: dataset.name, file: file, title: file.name, meta: "",
                                       line: Format.join([file.folder, dataset.name])))
            }
        }
        return found
    }

    public func show(_ found: StashFind) {
        choose(found.dataset)
        if let file = found.file, let state = media(of: found.dataset) {
            state.query = MediaQuery(sort: state.query.sort)
            state.select(file.id)
        } else if let position = found.position, let host = try? host(for: found.dataset) {
            host.app.search = ""
            host.app.pickedShown = false
            host.app.workspace = .items(.all)
            host.app.select(position)
        }
        reveal(false)
    }

    private static func candidatesOutsideFieldTable(_ token: String, in context: ModelContext) -> [Item] {
        let words = FetchDescriptor<Item>(predicate: #Predicate { item in
            item.name.localizedStandardContains(token) || item.manufacturer.localizedStandardContains(token)
                || item.modelType.localizedStandardContains(token) || item.manufacturerNumber.localizedStandardContains(token)
                || item.ean.localizedStandardContains(token) || item.tags.localizedStandardContains(token)
                || item.container.localizedStandardContains(token) || item.subcategory.localizedStandardContains(token)
                || item.mainCategory.localizedStandardContains(token) || item.dimensionsNote.localizedStandardContains(token)
                || item.electricalParameters.localizedStandardContains(token)
        })
        let named = (try? context.fetch(words)) ?? []
        guard let number = Int(token), !named.contains(where: { $0.position == number }) else { return named }
        let numbered = (try? context.fetch(FetchDescriptor<Item>(predicate: #Predicate { $0.position == number }))) ?? []
        return numbered + named
    }
}
