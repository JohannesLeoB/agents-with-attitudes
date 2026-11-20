import Foundation

public struct CIPack: Sendable {
    public var ink: String
    public var paper: String
    public var lineEdge: Double
    public var lineDimension: Double
    public var lineExtension: Double
    public var lineTick: Double
    public var textDimension: Double
    public var textTitle: Double
    public var weightTitle: Int
    public var tints: [String: String]
    public var accent: String
    public var iso: IsoStyle
    public var colorDimension = ""
    public var textCaption = 0.0
}

public struct IsoStyle: Sendable, Equatable {
    public var top: Double
    public var side: Double
    public var front: Double
    public var edge: Double
    public var outline: Double
    public var shadow: Double
    public var spread: Double
    public var accent: String?
    public var faces: [String]?
    public var accentColor: String?

    public init(top: Double, side: Double, front: Double, edge: Double, outline: Double,
                shadow: Double, spread: Double, accent: String?, faces: [String]? = nil, accentColor: String? = nil) {
        self.top = top; self.side = side; self.front = front; self.edge = edge
        self.outline = outline; self.shadow = shadow; self.spread = spread; self.accent = accent
        self.faces = faces; self.accentColor = accentColor
    }
}

public struct TemplatePack: Sendable {
    public var width: Double
    public var height: Double
    public var band: Double
    public var chainOffset: Double
    public var chainStep: Double
    public var minPaperLength: Double
    public var tick: Double
    public var extensionGap: Double
    public var titleOffset: Double
    public var noScale: String
    public var scales: [Double]
    public var isoScales: [Double]
    public var viewTitles: [String: String]
    public var titles: [String: String]
    public var dim: Dim?
    public var deck: Deck?
}

public struct Loaded<T: Sendable>: Sendable {
    public var pack: T
    public var defects: [String]
}

public enum Packs {
    public static func decodeCI(_ data: Data) throws -> Loaded<CIPack> {
        let r = try Reader(data, prefix: "ci")
        let iso = r.object("iso")
        var pack = CIPack(
            ink: r.color("ink"), paper: r.color("paper"),
            lineEdge: r.number("lineEdge"), lineDimension: r.number("lineDimension"), lineExtension: r.number("lineExtension"),
            lineTick: r.number("lineTick"), textDimension: r.number("textDimension"), textTitle: r.number("textTitle"),
            weightTitle: r.weight("weightTitle"),
            tints: r.colours("tints"), accent: r.color("accent"),
            iso: IsoStyle(top: iso.number("top"), side: iso.number("side"), front: iso.number("front"),
                          edge: iso.number("edge"), outline: iso.number("outline"),
                          shadow: iso.number("shadow"), spread: iso.number("spread"), accent: nil)
        )
        pack.colorDimension = r.color("colorDimension", or: pack.ink)
        pack.textCaption = r.number("textCaption", or: pack.textDimension)
        return Loaded(pack: pack, defects: r.defects + iso.defects)
    }

    public static func decodeTemplate(_ data: Data) throws -> Loaded<TemplatePack> {
        let r = try Reader(data, prefix: "template")
        var pack = TemplatePack(
            width: r.number("width"), height: r.number("height"),
            band: r.number("band"), chainOffset: r.number("chainOffset"), chainStep: r.number("chainStep"),
            minPaperLength: r.number("minPaperLength"), tick: r.number("tick"), extensionGap: r.number("extensionGap"),
            titleOffset: r.number("titleOffset"), noScale: r.text("noScale"),
            scales: r.ratios("scales"), isoScales: r.ratios("isoScales"),
            viewTitles: r.table("viewTitles"), titles: r.table("titles")
        )
        var defects = r.defects
        if pack.chainOffset + pack.chainStep >= pack.band, !defects.contains("template.band") { defects.append("template.band") }
        defects += studio(r, into: &pack)
        return Loaded(pack: pack, defects: defects)
    }
}

final class Reader {
    let root: [String: Any]
    let prefix: String
    private(set) var defects: [String] = []
    private var kids: [Reader] = []

    var deep: [String] { defects + kids.flatMap(\.deep) }

    init(_ data: Data, prefix: String) throws {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw DrawingError.pack(["\(prefix): no object"])
        }
        self.root = root
        self.prefix = prefix
    }

    init(_ root: [String: Any]?, prefix: String, missing: Bool) {
        self.root = root ?? [:]
        self.prefix = prefix
        if missing { defects.append(prefix) }
    }

    private func miss(_ key: String) { defects.append("\(prefix).\(key)") }

    func text(_ key: String) -> String {
        guard let v = root[key] as? String else { miss(key); return "" }
        return v
    }

    func number(_ key: String) -> Double {
        guard let v = root[key] as? Double, v.isFinite else { miss(key); return 0 }
        return v
    }

    func flag(_ key: String, or fallback: Bool) -> Bool { root[key] as? Bool ?? fallback }

    func number(_ key: String, or fallback: Double) -> Double {
        guard let raw = root[key] else { return fallback }
        guard let v = raw as? Double, v.isFinite else { miss(key); return fallback }
        return v
    }

    func color(_ key: String, or fallback: String) -> String {
        guard let raw = root[key] else { return fallback }
        guard let v = raw as? String, Reader.isColour(v) else { miss(key); return fallback }
        return v
    }

    func maybe(_ key: String) -> Reader? {
        guard let o = root[key] as? [String: Any] else { return nil }
        let kid = Reader(o, prefix: "\(prefix).\(key)", missing: false)
        kids.append(kid)
        return kid
    }

    func color(_ key: String) -> String {
        guard let v = root[key] as? String, Reader.isColour(v) else { miss(key); return "" }
        return v
    }

    func colours(_ key: String) -> [String: String] {
        var values = table(key)
        for (name, value) in values where !Reader.isColour(value) {
            defects.append("\(prefix).\(key).\(name)")
            values[name] = ""
        }
        return values
    }

    func weight(_ key: String) -> Int {
        guard let v = root[key] as? Double, let w = Int(exactly: v), (100...900).contains(w) else { miss(key); return 400 }
        return w
    }

    func ratios(_ key: String) -> [Double] {
        guard let v = root[key] as? [Any] else { miss(key); return [] }
        let valid = v.compactMap { $0 as? Double }.filter { $0.isFinite && $0 >= 1 && $0 <= 10000 }
        if valid.isEmpty || valid.count != v.count { miss(key) }
        return valid
    }

    static func isColour(_ s: String) -> Bool {
        s.count == 7 && s.hasPrefix("#") && s.dropFirst().allSatisfy { $0.isHexDigit }
    }

    func table(_ key: String) -> [String: String] {
        guard let v = root[key] as? [String: String] else { miss(key); return [:] }
        return v
    }

    func object(_ key: String) -> Reader {
        let o = root[key] as? [String: Any]
        let kid = Reader(o, prefix: "\(prefix).\(key)", missing: o == nil)
        kids.append(kid)
        return kid
    }
}
