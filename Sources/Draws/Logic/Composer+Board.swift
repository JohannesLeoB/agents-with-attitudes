import CoreGraphics
import Foundation

extension Composer {
    mutating func board(_ cells: [Cell]) throws {
        guard !cells.isEmpty else { throw DrawingError.empty }
        var ids = Set<String>()
        for cell in cells {
            guard ids.insert(cell.id).inserted else { throw DrawingError.duplicateID(cell.id) }
            if let s = cell.scale, !(s.isFinite && s > 0) { throw DrawingError.overflow }
            var sub = Composer(cellRequest(cell))
            let (scale, fits) = try sub.cellDraw(cell)
            sheet.items += sub.sheet.items
            sheet.picks += sub.sheet.picks
            for defect in sub.sheet.defects where !sheet.defects.contains(defect) { sheet.defects.append(defect) }
            sheet.cells.append(Placed(id: cell.id, scale: scale, fits: fits))
            caption(cell)
        }
    }

    private func cellRequest(_ cell: Cell) -> Request {
        var q = r
        q.scale = cell.scale
        q.dimensions = cell.dims
        let perspective = cell.view == .perspective
        q.iso = ViewSpec(kind: cell.view, azimuth: r.iso.azimuth, elevation: r.iso.elevation, distance: perspective ? r.iso.distance : nil)
        q.titleKey = perspective ? Request.perspectiveTitle : Request.isoTitle
        return q
    }

    private mutating func cellDraw(_ cell: Cell) throws -> (Double, Bool) {
        let t = r.template, f = cell.frame
        if cell.view == .iso || cell.view == .perspective {
            let room = CGRect(x: f.minX, y: f.minY + 2 * t.titleOffset, width: f.width, height: f.height - 2 * t.titleOffset)
            return try isoDraw(in: room, title: CGPoint(x: f.minX, y: f.minY + t.titleOffset), scales: r.scale.map { [$0] } ?? t.isoScales)
        }
        let raw = Projection.extent(r.parts, cell.view)
        let e = cell.view == .top ? raw : raw.union(CGRect(x: raw.minX, y: 0, width: raw.width, height: 0))
        let sorted = (r.scale.map { [$0] } ?? t.scales).sorted()
        let found = sorted.first { Double(e.width) / $0 + 2 * t.band <= f.width && Double(e.height) / $0 + 2 * t.band <= f.height }
        guard let n = found ?? sorted.last else { throw DrawingError.overflow }
        let w = Double(e.width) / n + 2 * t.band, h = Double(e.height) / n + 2 * t.band
        try view(cell.view, at: CGPoint(x: f.minX + (f.width - w) / 2, y: f.minY + (f.height - h) / 2), extent: e, scale: n)
        return (n, found != nil)
    }
}
