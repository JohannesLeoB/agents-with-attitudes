import Foundation

/// Page design of the moodboard, in points of the printed page; it comes from the drawing pack.
public struct BoardSetup: Decodable, Equatable, Sendable {
    public var width: Double = 842
    public var height: Double = 595
    public var margin: Double = 14
    public var head: Double = 80
    public var foot: Double = 34
    public var titleSize: Double = 24
    public var headSize: Double = 24
    public var markSize: Double = 7
    public var footDate: Double = 165
    public var signSize: Double = 44
    public var captionSize: Double = 6.8
    public var captionLine: Double = 9.5
    public var captionGap: Double = 6
    public var captionMinWidth: Double = 140
    public var gridGap: Double = 48
    public var gridGapDense: Double = 14
    public var gridShare: Double = 0.62
    public var gridRise: Double = 0.42
    public var snapSteps: Double = 40
    public var pieceWidth: Double = 0.3
    public var headings: [String] = []
    public var topics: [String] = []
    public var lines: Int = 3

    public init() {}

    enum CodingKeys: String, CodingKey {
        case width, height, margin, head, foot, titleSize, headSize, markSize, footDate, signSize, captionSize, captionLine, captionGap, captionMinWidth, gridGap,
             gridGapDense, gridShare, gridRise, snapSteps, pieceWidth, headings, topics, lines
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let base = BoardSetup()
        func number(_ key: CodingKeys, _ fallback: Double) throws -> Double { try values.decodeIfPresent(Double.self, forKey: key) ?? fallback }
        width = try number(.width, base.width)
        height = try number(.height, base.height)
        margin = try number(.margin, base.margin)
        head = try number(.head, base.head)
        foot = try number(.foot, base.foot)
        titleSize = try number(.titleSize, base.titleSize)
        headSize = try number(.headSize, base.headSize)
        markSize = try number(.markSize, base.markSize)
        footDate = try number(.footDate, base.footDate)
        signSize = try number(.signSize, base.signSize)
        captionSize = try number(.captionSize, base.captionSize)
        captionLine = try number(.captionLine, base.captionLine)
        captionGap = try number(.captionGap, base.captionGap)
        captionMinWidth = try number(.captionMinWidth, base.captionMinWidth)
        gridGap = try number(.gridGap, base.gridGap)
        gridGapDense = try number(.gridGapDense, base.gridGapDense)
        gridShare = try number(.gridShare, base.gridShare)
        gridRise = try number(.gridRise, base.gridRise)
        snapSteps = try number(.snapSteps, base.snapSteps)
        pieceWidth = try number(.pieceWidth, base.pieceWidth)
        headings = try values.decodeIfPresent([String].self, forKey: .headings) ?? []
        topics = try values.decodeIfPresent([String].self, forKey: .topics) ?? []
        lines = try values.decodeIfPresent(Int.self, forKey: .lines) ?? base.lines
    }
}
