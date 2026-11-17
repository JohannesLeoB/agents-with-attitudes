import Project
import Stash

extension AppSession {
    func cartLine(_ item: CartItem) -> CartLine? {
        for area in areas.ids {
            guard let shelf = areas.shelves[area],
                  let dataset = shelf.datasets.first(where: { shelf.space.id + "/" + $0.id == item.place }) else { continue }
            let name = (try? shelf.host(for: dataset.id))?.itemDetail(position: item.position)?.name ?? ""
            let title = "\(item.quantity)\u{00D7} #\(item.position)" + (name.isEmpty ? "" : " " + name)
            return CartLine(title: title, meta: dataset.name) { [weak self] in
                self?.desk.select(area)
                shelf.show(StashFind(dataset: dataset.id, datasetName: dataset.name, position: item.position, title: title, meta: "", line: ""))
            }
        }
        return nil
    }
}
