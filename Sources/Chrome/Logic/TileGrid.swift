import CoreGraphics

public struct TileGrid: Equatable {
    public var width: CGFloat = 0
    public var minimum: CGFloat = 0
    public var spacing: CGFloat = 0
    public var itemHeight: CGFloat = 0
    public var count = 0

    public init(width: CGFloat = 0, minimum: CGFloat = 0, spacing: CGFloat = 0, itemHeight: CGFloat = 0, count: Int = 0) {
        self.width = width
        self.minimum = minimum
        self.spacing = spacing
        self.itemHeight = itemHeight
        self.count = count
    }

    public var columns: Int {
        guard width > 0, minimum + spacing > 0 else { return 1 }
        return max(1, Int(((width + spacing) / (minimum + spacing)).rounded(.down)))
    }

    public var itemWidth: CGFloat {
        max(0, (width - CGFloat(columns - 1) * spacing) / CGFloat(columns))
    }

    private var pitch: CGFloat { itemHeight + spacing }

    public func frame(of index: Int) -> CGRect? {
        guard index >= 0, index < count, itemHeight > 0, width > 0 else { return nil }
        let column = index % columns
        let row = index / columns
        return CGRect(x: CGFloat(column) * (itemWidth + spacing), y: CGFloat(row) * pitch, width: itemWidth, height: itemHeight)
    }

    public func slots(near point: CGPoint, within reach: CGFloat) -> [(slot: Int, anchor: CGPoint)] {
        guard count > 0, itemHeight > 0, width > 0, point.y.isFinite, reach.isFinite else { return [] }
        let rows = (count + columns - 1) / columns
        let first = max(0, Int(((point.y - reach - itemHeight) / pitch).rounded(.down)))
        let last = min(rows - 1, Int(((point.y + reach) / pitch).rounded(.down)))
        guard first <= last else { return [] }
        return (first * columns..<min(count, (last + 1) * columns)).compactMap { index in
            frame(of: index).map { (slot: index, anchor: CGPoint(x: $0.midX, y: $0.midY)) }
        }
    }
}

public struct ScrollSpan: Equatable {
    public var offset: CGFloat = 0
    public var lower: CGFloat = 0
    public var upper: CGFloat = 0

    public init(offset: CGFloat = 0, lower: CGFloat = 0, upper: CGFloat = 0) {
        self.offset = offset
        self.lower = lower
        self.upper = upper
    }

    public func moved(by delta: CGFloat) -> CGFloat {
        min(max(offset + delta, lower), max(lower, upper))
    }
}

extension DragModel {
    public static func edgeScrollSpeed(at pointer: CGPoint, in viewport: CGRect, band: CGFloat, top: CGFloat) -> CGFloat {
        guard !viewport.isNull, !viewport.isEmpty, band > 0, pointer.x >= viewport.minX, pointer.x <= viewport.maxX else { return 0 }
        func push(_ distance: CGFloat) -> CGFloat {
            guard distance < band, distance > -band else { return 0 }
            let depth = min(1, (band - distance) / band)
            return top * depth * depth
        }
        let fromTop = pointer.y - viewport.minY
        let fromBottom = viewport.maxY - pointer.y
        return fromTop < fromBottom ? -push(fromTop) : push(fromBottom)
    }
}
