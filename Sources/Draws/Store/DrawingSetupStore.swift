import Foundation

public enum DrawingSetupStore {
    static let drawingKey = "drawing"

    public static func load(_ url: URL?) -> DrawingSetup {
        guard let url, let data = try? Data(contentsOf: url), let setup = try? JSONDecoder().decode(DrawingSetup.self, from: data) else {
            return .empty
        }
        return setup
    }

    static let layersKey = "layers"

    public static func packs(_ url: URL?, layers installed: [Data] = []) -> DrawingPacks {
        guard let url, let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let drawing = root[drawingKey] as? [String: Any] else {
            return .empty
        }
        func section(_ key: String) -> Data? {
            drawing[key].flatMap { try? JSONSerialization.data(withJSONObject: $0) }
        }
        var packs = DrawingPacks()
        if let data = section("ci"), let loaded = try? Packs.decodeCI(data) {
            packs.ci = loaded.pack
            packs.defects += loaded.defects
        } else {
            packs.defects.append("drawing.ci")
        }
        if let data = section("template"), let loaded = try? Packs.decodeTemplate(data) {
            packs.template = loaded.pack
            packs.defects += loaded.defects
        } else {
            packs.defects.append("drawing.template")
        }
        if let data = section("material"), let loaded = try? Packs.decodeMaterial(data) {
            packs.material = loaded.pack
            packs.defects += loaded.defects
        }
        let own = drawing["kitchen"] as? [String: Any]
        let layers = (own?[layersKey] as? [[String: Any]] ?? []) + installed.flatMap(SetupLayerEngine.layers)
        let applied = own.map { SetupLayerEngine.apply(layers, to: $0) }
        if let applied, let data = try? JSONSerialization.data(withJSONObject: applied.kitchen), let pack = try? KitchenSetup.decode(data) {
            packs.kitchen = pack
            packs.values = applied.values
        } else {
            packs.defects.append("drawing.kitchen")
        }
        if let data = section("layouts"), let layouts = try? JSONDecoder().decode([DrawingLayout].self, from: data) {
            packs.layouts = layouts
        }
        packs.perspective = drawing["perspective"] as? Double ?? 0
        let chain = drawing["chain"] as? [String: Any]
        packs.widthChain = chain?["width"] as? [String] ?? []
        packs.heightChain = chain?["height"] as? [String] ?? []
        return packs
    }
}
