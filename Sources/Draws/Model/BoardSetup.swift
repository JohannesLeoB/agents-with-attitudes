import AppKit
import Foundation

public struct BoardSetup: Decodable, Equatable, Sendable {
    public var width: Double = 842
    public var height: Double = 595
    public var captionSize: Double = 6.8
    public var captionLine: Double = 9.5
    public var captionGap: Double = 6
    public var captionMinWidth: Double = 140
    public var gridGap: Double = 48
    public var gridGapDense: Double = 14
    public var gridDenseFrom: Int = 4
    public var gridShare: Double = 0.62
    public var gridRise: Double = 0.42
    public var snapSteps: Double = 40
    public var pieceWidth: Double = 0.3
    public var lines: Int = 3
    public var captionLines: [String] = []
    public var cover: String = ""
    public var fileName: String = ""
    public var masters: [Master] = []
    public var fonts: [String: BoardFont] = [:]

    public init() {}

    enum CodingKeys: String, CodingKey {
        case width, height, captionSize, captionLine, captionGap, captionMinWidth, gridGap, gridGapDense, gridDenseFrom, gridShare, gridRise, snapSteps, pieceWidth,
             lines, captionLines, cover, fileName, masters, fonts
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let base = BoardSetup()
        func number(_ key: CodingKeys, _ fallback: Double) throws -> Double { try values.decodeIfPresent(Double.self, forKey: key) ?? fallback }
        width = try number(.width, base.width)
        height = try number(.height, base.height)
        captionSize = try number(.captionSize, base.captionSize)
        captionLine = try number(.captionLine, base.captionLine)
        captionGap = try number(.captionGap, base.captionGap)
        captionMinWidth = try number(.captionMinWidth, base.captionMinWidth)
        gridGap = try number(.gridGap, base.gridGap)
        gridGapDense = try number(.gridGapDense, base.gridGapDense)
        gridDenseFrom = try values.decodeIfPresent(Int.self, forKey: .gridDenseFrom) ?? base.gridDenseFrom
        gridShare = try number(.gridShare, base.gridShare)
        gridRise = try number(.gridRise, base.gridRise)
        snapSteps = try number(.snapSteps, base.snapSteps)
        pieceWidth = try number(.pieceWidth, base.pieceWidth)
        lines = try values.decodeIfPresent(Int.self, forKey: .lines) ?? base.lines
        captionLines = try values.decodeIfPresent([String].self, forKey: .captionLines) ?? []
        cover = try values.decodeIfPresent(String.self, forKey: .cover) ?? ""
        fileName = try values.decodeIfPresent(String.self, forKey: .fileName) ?? ""
        masters = try values.decodeIfPresent([Master].self, forKey: .masters) ?? []
        fonts = try values.decodeIfPresent([String: BoardFont].self, forKey: .fonts) ?? [:]
    }

    public func font(_ role: String) -> BoardFont { fonts[role] ?? BoardFont() }
}

public struct BoardFont: Codable, Equatable, Sendable {
    public var family: String
    public var weight: Int

    public static let system = "system"
    public static let monospaced = "monospaced"
    public static let generic: Set<String> = [system, monospaced]

    public var installed: Bool {
        Self.generic.contains(family) || NSFontManager.shared.availableMembers(ofFontFamily: family) != nil
    }

    public init(family: String = BoardFont.system, weight: Int = 400) {
        self.family = family
        self.weight = weight
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        family = try values.decodeIfPresent(String.self, forKey: .family) ?? Self.system
        weight = try values.decodeIfPresent(Int.self, forKey: .weight) ?? 400
    }

    enum CodingKeys: String, CodingKey {
        case family, weight
    }
}

extension BoardSetup {
    public func master(_ id: String?) -> Master? {
        id.flatMap { id in masters.first { $0.id == id } }
    }

    public func resolved(_ id: String?) -> Master? {
        guard var master = master(id) else { return nil }
        var seen: Set<String> = [master.id]
        var base = master.base
        while let next = self.master(base), seen.insert(next.id).inserted {
            master.fields = next.fields + master.fields
            if master.area == nil { master.area = next.area }
            base = next.base
        }
        return master
    }

    public var pageMasters: [Master] {
        let bases = Set(masters.compactMap(\.base))
        return masters.filter { $0.id != cover && !bases.contains($0.id) }
    }
}
