import CoreGraphics
import Foundation

struct Composer {
    let r: Request
    var sheet: Sheet

    init(_ r: Request) {
        self.r = r
        sheet = Sheet(width: r.template.width, height: r.template.height, fonts: r.fonts, paper: r.ci.paper)
    }

    mutating func tint(_ material: String) -> String? {
        if let t = r.ci.tints[material], !t.isEmpty { return t }
        let defect = "ci.tints.\(material)"
        if !sheet.defects.contains(defect) { sheet.defects.append(defect) }
        return nil
    }

    mutating func view(_ k: ViewKind, at o: CGPoint, extent e: CGRect, scale n: Double) throws {
        let t = r.template, ci = r.ci
        let band = t.band
        func px(_ u: Double) -> Double { o.x + band + (u - e.minX) / n }
        func py(_ v: Double) -> Double { o.y + band + (e.maxY - v) / n }
        func paper(_ rect: CGRect) -> CGRect {
            CGRect(x: px(rect.minX), y: py(rect.maxY), width: rect.width / n, height: rect.height / n)
        }
        let material = Dictionary(r.parts.map { ($0.id, $0.material) }, uniquingKeysWith: { first, _ in first })
        if Projection.hulls(r.parts) {
            for f in try Projection.faces(r.parts, spec: Projection.spec(k), flat: true) {
                let poly = f.poly.map { CGPoint(x: px(Double($0.x)), y: py(Double($0.y))) }
                sheet.items.append(.polygon(poly, fill: tint(material[f.partID] ?? ""), stroke: ci.ink, width: ci.lineEdge))
                sheet.picks.append(Pick(id: f.partID, polygon: poly))
            }
        } else {
            for entry in try Projection.visibleRects(r.parts, k).reversed() {
                let fill = tint(material[entry.id] ?? "")
                if !entry.rects.isEmpty, let p = r.parts.first(where: { $0.id == entry.id }) {
                    let box = paper(Projection.rect(p, k))
                    sheet.items.append(.rect(box, fill: fill, stroke: nil, width: 0))
                    sheet.picks.append(Pick(id: p.id, polygon: [CGPoint(x: box.minX, y: box.minY), CGPoint(x: box.maxX, y: box.minY), CGPoint(x: box.maxX, y: box.maxY), CGPoint(x: box.minX, y: box.maxY)]))
                }
                for (a, b) in Composer.outline(entry.rects) {
                    sheet.items.append(.line(CGPoint(x: px(Double(a.x)), y: py(Double(a.y))),
                                             CGPoint(x: px(Double(b.x)), y: py(Double(b.y))), width: ci.lineEdge, color: ci.ink))
                }
            }
        }
        let title = t.viewTitles[k.rawValue] ?? ""
        if title.isEmpty { sheet.defects.append("template.viewTitles.\(k.rawValue)") }
        sheet.items.append(.text("\(title)  1:\(Int(n))", at: CGPoint(x: o.x + band, y: o.y + band - t.titleOffset),
                                 size: ci.textTitle, anchor: .start, weight: ci.weightTitle, color: ci.ink, rotation: 0))
        guard r.dimensions else { return }
        func split(_ roles: Set<String>?, _ edges: (CGRect) -> [Double]) -> (free: [Double], fixed: [Double]) {
            let chosen = roles.map { roles in r.parts.filter { roles.contains($0.role ?? "") } } ?? r.parts
            let parts = chosen.isEmpty ? r.parts : chosen
            let loose = r.loose ?? []
            return (parts.filter { r.loose == nil || loose.contains($0.role ?? "") }.flatMap { edges(Projection.rect($0, k)) },
                    parts.filter { r.loose != nil && !loose.contains($0.role ?? "") }.flatMap { edges(Projection.rect($0, k)) })
        }
        let us = split(r.widthRoles) { [Double($0.minX), Double($0.maxX)] }
        let vs = split(k == .top ? r.widthRoles : r.heightRoles) { [Double($0.minY), Double($0.maxY)] }
        let horizontal = Dimensioner.chain(edges: us.free, fixed: us.fixed, scale: n, minPaperLen: t.minPaperLength, joint: r.joint,
                                           baseOffset: t.chainOffset, step: t.chainStep, horizontal: true)
        let vertical = Dimensioner.chain(edges: vs.free, fixed: vs.fixed, datum: k == .top ? nil : 0, scale: n, minPaperLen: t.minPaperLength,
                                         joint: r.joint, baseOffset: t.chainOffset, step: t.chainStep, horizontal: false)
        let bottom = py(e.minY), left = px(e.minX)
        for d in horizontal {
            let y = bottom + d.offsetPaper, a = px(d.from), b = px(d.to)
            dimension(from: CGPoint(x: a, y: y), to: CGPoint(x: b, y: y),
                      extFrom: CGPoint(x: a, y: bottom + t.extensionGap), extFrom2: CGPoint(x: b, y: bottom + t.extensionGap),
                      text: d.text, rotation: 0)
        }
        for d in vertical {
            let x = left - d.offsetPaper, a = py(d.from), b = py(d.to)
            dimension(from: CGPoint(x: x, y: a), to: CGPoint(x: x, y: b),
                      extFrom: CGPoint(x: left - t.extensionGap, y: a), extFrom2: CGPoint(x: left - t.extensionGap, y: b),
                      text: d.text, rotation: -90)
        }
    }

    static func outline(_ pieces: [CGRect]) -> [(CGPoint, CGPoint)] {
        let e = CGFloat(Order.epsilon)
        var out: [(CGPoint, CGPoint)] = []
        for (i, p) in pieces.enumerated() {
            let others = pieces.enumerated().filter { $0.offset != i }.map(\.element)
            let edges: [(fixed: CGFloat, from: CGFloat, to: CGFloat, horizontal: Bool, outside: (CGRect) -> CGFloat)] = [
                (p.minY, p.minX, p.maxX, true, { $0.maxY }), (p.maxY, p.minX, p.maxX, true, { $0.minY }),
                (p.minX, p.minY, p.maxY, false, { $0.maxX }), (p.maxX, p.minY, p.maxY, false, { $0.minX })
            ]
            for edge in edges {
                var free = [(edge.from, edge.to)]
                for o in others where abs(edge.outside(o) - edge.fixed) <= e {
                    let (lo, hi) = edge.horizontal ? (o.minX, o.maxX) : (o.minY, o.maxY)
                    free = free.flatMap { s -> [(CGFloat, CGFloat)] in
                        [(s.0, min(s.1, lo)), (max(s.0, hi), s.1)].filter { $0.1 - $0.0 > e }
                    }
                }
                for s in free {
                    out.append(edge.horizontal ? (CGPoint(x: s.0, y: edge.fixed), CGPoint(x: s.1, y: edge.fixed))
                                               : (CGPoint(x: edge.fixed, y: s.0), CGPoint(x: edge.fixed, y: s.1)))
                }
            }
        }
        return out
    }

    mutating func dimension(from a: CGPoint, to b: CGPoint, extFrom ea: CGPoint, extFrom2 eb: CGPoint, text: String, rotation: Double) {
        if let d = r.template.dim { return styled(d, from: a, to: b, extFrom: ea, extFrom2: eb, text: text, rotation: rotation) }
        let ci = r.ci, tk = r.template.tick
        sheet.items.append(.line(a, b, width: ci.lineDimension, color: ci.ink))
        let vertical = rotation != 0
        for (end, ext) in [(a, ea), (b, eb)] {
            let over = vertical ? CGPoint(x: end.x - tk, y: end.y) : CGPoint(x: end.x, y: end.y + tk)
            sheet.items.append(.line(ext, over, width: ci.lineExtension, color: ci.ink))
            sheet.items.append(.line(CGPoint(x: end.x - tk / 2, y: end.y + tk / 2), CGPoint(x: end.x + tk / 2, y: end.y - tk / 2),
                                     width: ci.lineTick, color: ci.ink))
        }
        let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        let at = vertical ? CGPoint(x: mid.x - tk / 2, y: mid.y) : CGPoint(x: mid.x, y: mid.y - tk / 2)
        sheet.items.append(.text(text, at: at, size: ci.textDimension, anchor: .middle, weight: 400, color: ci.ink, rotation: rotation))
    }

    mutating func isoDraw(in room: CGRect, title at: CGPoint, scales: [Double]) throws -> (scale: Double, fits: Bool) {
        let t = r.template, ci = r.ci, s = r.style ?? ci.iso
        let faces = try Projection.faces(r.parts, spec: r.iso, shadow: s.shadow > 0 ? s.spread : nil)
        let xs = faces.flatMap { $0.poly.map { Double($0.x) } }, ys = faces.flatMap { $0.poly.map { Double($0.y) } }
        guard let x0 = xs.min(), let x1 = xs.max(), let y0 = ys.min(), let y1 = ys.max() else { throw DrawingError.empty }
        let sorted = scales.sorted()
        let found = sorted.first(where: { (x1 - x0) / $0 <= room.width && (y1 - y0) / $0 <= room.height })
        guard let n = found ?? sorted.last else { throw DrawingError.overflow }
        let cx = room.minX + room.width / 2, cy = room.minY + room.height / 2
        let mx = (x0 + x1) / 2, my = (y0 + y1) / 2
        let material = Dictionary(r.parts.map { ($0.id, $0.material) }, uniquingKeysWith: { first, _ in first })
        func paper(_ f: Face2D) -> [CGPoint] {
            f.poly.map { CGPoint(x: cx + (Double($0.x) - mx) / n, y: cy - (Double($0.y) - my) / n) }
        }
        let shadows = faces.filter { $0.normal == Projection.shadowNormal }
        let solids = faces.filter { $0.normal != Projection.shadowNormal }
        for f in shadows {
            sheet.items.append(.polygon(paper(f), fill: HexColor.mix(ci.ink, ci.paper, s.shadow), stroke: nil, width: 0))
        }
        if s.outline > 0 {
            for f in solids {
                sheet.items.append(.polygon(paper(f), fill: ci.ink, stroke: ci.ink, width: 2 * s.outline))
            }
        }
        for f in solids {
            let face = f.normal == 5 ? 0 : (f.normal == 2 || f.normal == 3 ? 1 : 2)
            let shade = [s.top, s.side, s.front][face]
            let fill: String?
            if f.partID == s.accent {
                fill = HexColor.scale(s.accentColor ?? ci.accent, shade)
            } else if let tones = s.faces, tones.count == 3 {
                fill = tones[face]
            } else {
                fill = tint(material[f.partID] ?? "").map { HexColor.scale($0, shade) }
            }
            let outline = paper(f)
            sheet.picks.append(Pick(id: f.partID, polygon: outline))
            sheet.items.append(.polygon(outline, fill: fill, stroke: ci.ink, width: s.edge))
        }
        let pattern = t.titles[r.titleKey] ?? ""
        if pattern.isEmpty { sheet.defects.append("template.titles.\(r.titleKey)") }
        let title = pattern
            .replacingOccurrences(of: "{az}", with: String(format: "%.0f", r.iso.azimuth))
            .replacingOccurrences(of: "{el}", with: String(format: "%.3f", r.iso.elevation)) + (r.iso.distance == nil ? "   1:\(Int(n))" : "")
        sheet.items.append(.text(title, at: at, size: ci.textTitle, anchor: .start, weight: ci.weightTitle, color: ci.ink, rotation: 0))
        return (n, found != nil)
    }

    mutating func styled(_ d: TemplatePack.Dim, from a: CGPoint, to b: CGPoint, extFrom ea: CGPoint, extFrom2 eb: CGPoint,
                         text: String, rotation: Double) {
        let ci = r.ci, ink = ci.colorDimension
        let length = hypot(b.x - a.x, b.y - a.y)
        let u = length > 0 ? CGPoint(x: (b.x - a.x) / length, y: (b.y - a.y) / length) : CGPoint(x: 1, y: 0)
        rule(CGPoint(x: a.x - u.x * d.stub, y: a.y - u.y * d.stub), CGPoint(x: b.x + u.x * d.stub, y: b.y + u.y * d.stub),
             width: ci.lineDimension, color: ink)
        let vertical = rotation != 0, half = d.tick / (2 * 2.0.squareRoot())
        for (end, ext) in [(a, ea), (b, eb)] {
            let over = vertical ? CGPoint(x: end.x - d.overrun, y: end.y) : CGPoint(x: end.x, y: end.y + d.overrun)
            rule(ext, over, width: ci.lineExtension, color: ink)
            rule(CGPoint(x: end.x - half, y: end.y + half), CGPoint(x: end.x + half, y: end.y - half), width: ci.lineTick, color: ink)
        }
        let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        put(text, at: vertical ? CGPoint(x: mid.x - d.text, y: mid.y) : CGPoint(x: mid.x, y: mid.y - d.text),
            size: ci.textDimension, mono: true, anchor: .middle, color: ink, rotation: rotation)
    }
}
