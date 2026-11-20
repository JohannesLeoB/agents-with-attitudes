import Foundation

public extension TemplatePack {
    struct Dim: Sendable, Equatable {
        public var tick: Double
        public var overrun: Double
        public var stub: Double
        public var text: Double
    }

    struct Deck: Sendable, Equatable {
        public var caps: Bool
        public var captionLeading: Double
        public var captionGap: Double
    }
}

extension Packs {
    static func studio(_ r: Reader, into pack: inout TemplatePack) -> [String] {
        var defects: [String] = []
        if let d = r.maybe("dim") {
            pack.dim = .init(tick: d.number("tick"), overrun: d.number("overrun"), stub: d.number("stub"), text: d.number("text"))
            defects += d.deep
        }
        if let d = r.maybe("deck") {
            let caption = d.object("caption")
            pack.deck = .init(caps: d.flag("caps", or: false), captionLeading: caption.number("leading"), captionGap: caption.number("gap"))
            defects += d.deep
        }
        return defects
    }
}
