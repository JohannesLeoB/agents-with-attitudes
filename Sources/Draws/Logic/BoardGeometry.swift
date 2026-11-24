import CoreGraphics
import Foundation

/// Where things sit on a moodboard page, in points of the printed page.
public struct BoardGeometry: Sendable {
    public let setup: BoardSetup
    /// Where pictures may go: the master's area, else the whole page.
    public let content: CGRect

    public init(_ setup: BoardSetup, master: Master? = nil) {
        self.setup = setup
        content = master?.area.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) }
            ?? CGRect(x: 0, y: 0, width: setup.width, height: setup.height)
    }

    public var page: CGSize { CGSize(width: setup.width, height: setup.height) }

    private func gap(_ columns: Int) -> Double {
        columns >= 4 ? setup.gridGapDense : setup.gridGap
    }

    private func captionRoom() -> Double {
        Double(setup.lines) * setup.captionLine + setup.captionGap * 2
    }

    /// Tile of a grid page; one column takes the whole content area above its caption.
    public func tile(columns: Int, index: Int) -> CGRect {
        let area = content
        let count = max(1, columns)
        guard count > 1 else {
            return CGRect(x: area.minX, y: area.minY, width: area.width, height: area.height - captionRoom())
        }
        let spacing = gap(count)
        let width = (area.width - Double(count - 1) * spacing) / Double(count)
        let height = min(width, area.height * setup.gridShare)
        let column = index % count
        return CGRect(x: area.minX + Double(column) * (width + spacing), y: area.minY + (area.height - height) * setup.gridRise,
                      width: width, height: height)
    }

    public func captionWidth(columns: Int) -> Double {
        let count = max(1, columns)
        guard count > 1 else { return content.width }
        let spacing = gap(count)
        return (content.width - Double(count - 1) * spacing) / Double(count) + spacing
    }

    /// Frame of a collage piece; without its own height it keeps the picture's proportion.
    public func frame(_ piece: BoardPiece, aspect: Double) -> CGRect {
        let area = content
        let width = area.width * min(max(piece.width, 0.05), 1)
        let height = piece.height.map { area.height * min(max($0, 0.04), 1) } ?? width * max(0.1, aspect)
        return CGRect(x: area.minX + area.width * min(max(piece.x, 0), 1), y: area.minY + area.height * min(max(piece.y, 0), 1),
                      width: width, height: height)
    }

    /// Frame of a piece shown in a grid: the picture fitted inside its tile, centred across it and kept to its bottom.
    public func fitted(_ tile: CGRect, aspect: Double) -> CGRect {
        guard aspect > 0 else { return tile }
        var size = CGSize(width: tile.width, height: tile.width * aspect)
        if size.height > tile.height { size = CGSize(width: tile.height / aspect, height: tile.height) }
        let x = tile.minX + (tile.width - size.width) / 2
        return CGRect(x: x, y: tile.maxY - size.height, width: size.width, height: size.height)
    }

    /// Start places for new collage pieces, stepping over the page so they do not stack.
    public func cascade(_ index: Int) -> (x: Double, y: Double) {
        let column = index % 3
        let row = (index / 3) % 3
        return (0.06 + Double(column) * 0.30 + Double(row) * 0.04, 0.04 + Double(row) * 0.26 + Double(column) * 0.03)
    }

    public func snapped(_ share: Double) -> Double {
        guard setup.snapSteps > 0 else { return min(max(share, 0), 1) }
        return min(max((share * setup.snapSteps).rounded() / setup.snapSteps, 0), 1)
    }

    public func share(of point: CGPoint) -> (x: Double, y: Double) {
        let area = content
        return ((point.x - area.minX) / area.width, (point.y - area.minY) / area.height)
    }

    public enum CaptionPlace: CaseIterable, Sendable {
        case belowLeft, aboveLeft, belowRight, aboveRight

        public var leading: Bool { self == .belowLeft || self == .aboveLeft }
        public var below: Bool { self == .belowLeft || self == .belowRight }
    }

    public func caption(for picture: CGRect, lines: Int, place: CaptionPlace) -> CGRect {
        let width = max(picture.width, setup.captionMinWidth)
        let height = Double(max(1, lines)) * setup.captionLine + 4
        let x = place.leading ? picture.minX : picture.maxX - width
        let y = place.below ? picture.maxY + setup.captionGap : picture.minY - setup.captionGap - height
        return CGRect(x: x, y: y, width: width, height: height)
    }

    /// The caption corner that covers the fewest other pictures and stays on the page.
    public func bestPlace(for picture: CGRect, lines: Int, others: [CGRect]) -> CaptionPlace {
        let allowed = content.insetBy(dx: -setup.captionGap, dy: -setup.captionGap)
        return CaptionPlace.allCases.min { cost(picture, lines, $0, others, allowed) < cost(picture, lines, $1, others, allowed) } ?? .belowLeft
    }

    private func cost(_ picture: CGRect, _ lines: Int, _ place: CaptionPlace, _ others: [CGRect], _ allowed: CGRect) -> Double {
        let box = caption(for: picture, lines: lines, place: place)
        let covered = others.map { box.intersection($0) }.filter { !$0.isNull }.reduce(0) { $0 + $1.width * $1.height }
        return covered + (allowed.contains(box) ? 0 : page.width * page.height)
    }
}
