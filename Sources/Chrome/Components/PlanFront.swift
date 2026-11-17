import Design
import SwiftUI

public struct PlanFront: View {
    @Environment(\.appearance) private var appearance
    let widths: [Double]
    let faces: [SegmentFace]
    let worktop: Double
    let carcass: Double
    let plinth: Double
    let stroke: Double
    let fine: Double
    let marked: Set<Int>

    public init(widths: [Double], faces: [SegmentFace], worktop: Double, carcass: Double, plinth: Double, stroke: Double, fine: Double,
                marked: Set<Int> = []) {
        self.widths = widths
        self.faces = faces
        self.worktop = worktop
        self.carcass = carcass
        self.plinth = plinth
        self.stroke = stroke
        self.fine = fine
        self.marked = marked
    }

    public var body: some View {
        let ink = appearance.color(\.sheetInk)
        let geometry = FrontGeometry(widths: widths, faces: faces, worktop: worktop, carcass: carcass, plinth: plinth)
        ZStack(alignment: .topLeading) {
            FrontShape(geometry: geometry, detail: false).stroke(ink, lineWidth: CGFloat(stroke))
            FrontShape(geometry: geometry, detail: true).stroke(ink, lineWidth: CGFloat(fine))
            if !marked.isEmpty {
                MarkShape(geometry: geometry, marked: marked)
                    .stroke(appearance.color(\.signal), lineWidth: CGFloat(stroke * Tokens.Ratio.planMarkStroke))
            }
        }
        .frame(width: CGFloat(widths.reduce(0, +)), height: CGFloat(worktop + carcass + plinth))
        .accessibilityHidden(true)
    }
}

struct FrontGeometry {
    let widths: [Double]
    let faces: [SegmentFace]
    let worktop: Double
    let carcass: Double
    let plinth: Double

    var total: Double { widths.reduce(0, +) }

    var starts: [Double] {
        var x = 0.0
        return widths.map { width in
            defer { x += width }
            return x
        }
    }
}

struct FrontShape: Shape {
    let geometry: FrontGeometry
    let detail: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let top = geometry.worktop
        let height = geometry.carcass
        if !detail {
            if top > 0 { path.addRect(CGRect(x: 0, y: 0, width: geometry.total, height: top)) }
            for (x, width) in zip(geometry.starts, geometry.widths) {
                path.addRect(CGRect(x: x, y: top, width: width, height: height))
            }
            if geometry.plinth > 0 {
                path.addRect(CGRect(x: 0, y: top + height, width: geometry.total, height: geometry.plinth))
            }
            return path
        }
        for (index, x) in geometry.starts.enumerated() where geometry.faces.indices.contains(index) {
            let box = CGRect(x: x, y: top, width: geometry.widths[index], height: height)
            draw(geometry.faces[index], in: box, into: &path)
        }
        return path
    }

    private func draw(_ face: SegmentFace, in box: CGRect, into path: inout Path) {
        switch face {
        case .door:
            handle(in: box, into: &path)
        case .sink:
            let width = box.width * Tokens.Ratio.segmentSinkWidth
            let left = box.midX - width / 2
            let depth = box.height * Tokens.Ratio.planSinkDepth
            path.move(to: CGPoint(x: left, y: box.minY))
            path.addLine(to: CGPoint(x: left, y: box.minY + depth))
            path.addLine(to: CGPoint(x: left + width, y: box.minY + depth))
            path.addLine(to: CGPoint(x: left + width, y: box.minY))
            handle(in: box, into: &path)
        case .appliance:
            let y = box.minY + box.height * Tokens.Ratio.planApplianceBand
            path.move(to: CGPoint(x: box.minX, y: y))
            path.addLine(to: CGPoint(x: box.maxX, y: y))
        case .drawers(let count):
            drawers(count, in: box, into: &path)
        case .leaves(let leaves):
            for leaf in leaves {
                let frame = CGRect(x: box.minX + leaf.frame.minX * box.width, y: box.minY + leaf.frame.minY * box.height,
                                   width: leaf.frame.width * box.width, height: leaf.frame.height * box.height)
                path.addRect(frame)
                LeafShape.detail(leaf, in: frame, into: &path)
                LeafShape.grip(leaf, in: frame, into: &path)
            }
        case .fitted(let fills):
            guard !fills.isEmpty else { return }
            let step = box.height / Double(fills.count)
            for (index, fill) in fills.enumerated() {
                let band = CGRect(x: box.minX, y: box.minY + step * Double(index), width: box.width, height: step)
                if index > 0 {
                    path.move(to: CGPoint(x: band.minX, y: band.minY))
                    path.addLine(to: CGPoint(x: band.maxX, y: band.minY))
                }
                draw(fill, in: band, into: &path)
            }
        }
    }

    private func draw(_ fill: SegmentFill, in band: CGRect, into path: inout Path) {
        switch fill {
        case .drawers(let count):
            drawers(count, in: band, into: &path)
        case .open:
            break
        case .shelves(let count):
            let step = band.height / Double(max(count, 1) + 1)
            for index in 1...max(count, 1) {
                let y = band.minY + step * Double(index)
                path.move(to: CGPoint(x: band.minX, y: y))
                path.addLine(to: CGPoint(x: band.maxX, y: y))
            }
        case .appliance:
            path.move(to: CGPoint(x: band.minX, y: band.minY))
            path.addLine(to: CGPoint(x: band.maxX, y: band.maxY))
            path.move(to: CGPoint(x: band.maxX, y: band.minY))
            path.addLine(to: CGPoint(x: band.minX, y: band.maxY))
        }
    }

    private func drawers(_ count: Int, in box: CGRect, into path: inout Path) {
        let count = max(count, 1)
        let step = box.height / Double(count)
        let grip = box.width * Tokens.Ratio.segmentDrawerHandle
        for index in 0..<count {
            let y = box.minY + step * Double(index)
            if index > 0 {
                path.move(to: CGPoint(x: box.minX, y: y))
                path.addLine(to: CGPoint(x: box.maxX, y: y))
            }
            let gripY = y + step * Tokens.Ratio.planDrawerGrip
            path.move(to: CGPoint(x: box.midX - grip / 2, y: gripY))
            path.addLine(to: CGPoint(x: box.midX + grip / 2, y: gripY))
        }
    }

    private func handle(in box: CGRect, into path: inout Path) {
        let x = box.maxX - box.width * Tokens.Ratio.planInset
        let y = box.minY + box.height * Tokens.Ratio.planInset
        path.move(to: CGPoint(x: x, y: y))
        path.addLine(to: CGPoint(x: x, y: y + box.height * Tokens.Ratio.planHandle))
    }
}

struct MarkShape: Shape {
    let geometry: FrontGeometry
    let marked: Set<Int>

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for (index, x) in geometry.starts.enumerated() where marked.contains(index) {
            path.addRect(CGRect(x: x, y: geometry.worktop, width: geometry.widths[index], height: geometry.carcass))
        }
        return path
    }
}
