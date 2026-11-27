import Foundation

public enum DrawingSetupStore {
    static let drawingKey = "drawing"

    public static func load(_ url: URL?) -> DrawingSetup {
        guard let url, let data = try? Data(contentsOf: url), let setup = try? JSONDecoder().decode(DrawingSetup.self, from: data) else {
            return .empty
        }
        return setup
    }

    public static func problem(_ url: URL?) -> String? {
        guard let url else { return nil }
        guard let data = try? Data(contentsOf: url) else { return url.lastPathComponent }
        do {
            _ = try JSONDecoder().decode(DrawingSetup.self, from: data)
            return nil
        } catch let DecodingError.dataCorrupted(context) {
            return place(url, context)
        } catch let DecodingError.keyNotFound(key, context) {
            return place(url, context, key.stringValue)
        } catch let DecodingError.typeMismatch(_, context) {
            return place(url, context)
        } catch let DecodingError.valueNotFound(_, context) {
            return place(url, context)
        } catch {
            return url.lastPathComponent
        }
    }

    private static func place(_ url: URL, _ context: DecodingError.Context, _ missing: String? = nil) -> String {
        var path = ""
        for key in context.codingPath {
            if let index = key.intValue {
                path += "[" + String(index) + "]"
            } else {
                path += (path.isEmpty ? "" : ".") + key.stringValue
            }
        }
        if let missing { path += (path.isEmpty ? "" : ".") + missing }
        return path.isEmpty ? url.lastPathComponent : url.lastPathComponent + " › " + path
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
