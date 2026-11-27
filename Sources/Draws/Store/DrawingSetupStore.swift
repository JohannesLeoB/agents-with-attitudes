import Foundation

public enum DrawingSetupStore {
    static let drawingKey = "drawing"

    public static func load(_ url: URL?) -> DrawingSetup {
        guard let url, let data = try? Data(contentsOf: url), let setup = try? JSONDecoder().decode(DrawingSetup.self, from: data) else {
            return .empty
        }
        return setup
    }

    public static func problem(_ url: URL?) -> SetupProblem? {
        guard let url else { return nil }
        let file = url.lastPathComponent
        guard let data = try? Data(contentsOf: url) else { return SetupProblem(file: file) }
        do {
            _ = try JSONDecoder().decode(DrawingSetup.self, from: data)
            return nil
        } catch let DecodingError.dataCorrupted(context) {
            return place(file, context, in: data)
        } catch let DecodingError.keyNotFound(key, context) {
            return place(file, context, key.stringValue, in: data)
        } catch let DecodingError.typeMismatch(_, context) {
            return place(file, context, in: data)
        } catch let DecodingError.valueNotFound(_, context) {
            return place(file, context, in: data)
        } catch {
            return SetupProblem(file: file)
        }
    }

    private static func place(_ file: String, _ context: DecodingError.Context, _ missing: String? = nil, in data: Data) -> SetupProblem {
        var path = ""
        for key in context.codingPath {
            if let index = key.intValue {
                path += "[" + String(index) + "]"
            } else {
                path += (path.isEmpty ? "" : ".") + key.stringValue
            }
        }
        if let missing { path += (path.isEmpty ? "" : ".") + missing }
        let offset = (context.underlyingError as NSError?)?.userInfo[jsonIndexKey] as? Int
        let spot = offset.map { spot(of: $0, in: data) }
        return SetupProblem(file: file, path: path, line: spot?.line, column: spot?.column)
    }

    static func spot(of offset: Int, in data: Data) -> (line: Int, column: Int) {
        let head = data.prefix(max(0, offset))
        let lines = head.split(separator: newline, omittingEmptySubsequences: false)
        let column = String(decoding: lines.last ?? Data().prefix(0), as: UTF8.self).count + 1
        return (lines.count, column)
    }

    private static let jsonIndexKey = "NSJSONSerializationErrorIndex"
    private static let newline = UInt8(ascii: "\n")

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
        if let data = section("layouts") {
            if let layouts = try? JSONDecoder().decode([DrawingLayout].self, from: data) {
                packs.layouts = layouts
            } else {
                packs.defects.append("drawing.layouts")
            }
        }
        packs.perspective = drawing["perspective"] as? Double ?? 0
        let chain = drawing["chain"] as? [String: Any]
        packs.widthChain = chain?["width"] as? [String] ?? []
        packs.heightChain = chain?["height"] as? [String] ?? []
        return packs
    }
}
