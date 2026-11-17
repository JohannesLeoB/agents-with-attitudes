import AppKit
import Chrome
import Core
import Design
import Draws
import SwiftUI

struct PlanSheet: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let variant: Variant
    let unit: Double
    let date: Date
    let printed: Bool

    private var sheet: SheetTemplate { draws.setup.sheet }

    private var type: Double { unit / PlanEngine.pointsPerMillimetre }

    private func shown(_ layer: EditorLayer) -> Double {
        !printed && draws.isHidden(layer) ? Tokens.Opacity.canvasHidden : 1
    }

    var body: some View {
        let scale = PlanEngine.scale(variant, setup: draws.setup)
        SheetPaper(width: sheet.width * unit, height: sheet.height * unit, margin: sheet.margin * unit, stroke: sheet.thick * unit,
                   lifted: !printed) {
            HStack(alignment: .top, spacing: 0) {
                drawing(scale: scale)
                    .frame(width: CGFloat((sheet.width - sheet.margin * 2 - sheet.column) * unit),
                           height: CGFloat((sheet.height - sheet.margin * 2) * unit), alignment: .topLeading)
                Rectangle()
                    .fill(appearance.color(\.sheetInk))
                    .frame(width: CGFloat(sheet.thin * unit), height: CGFloat((sheet.height - sheet.margin * 2) * unit))
                column(scale: scale)
                    .frame(width: CGFloat((sheet.column - sheet.thin) * unit), height: CGFloat((sheet.height - sheet.margin * 2) * unit),
                           alignment: .topLeading)
            }
        }
    }

    @ViewBuilder
    private func drawing(scale: Int?) -> some View {
        let gap = sheet.gap * unit
        if let scale {
            VStack(alignment: .leading, spacing: CGFloat(gap)) {
                ForEach(Array(variant.zones.enumerated()), id: \.element.id) { index, zone in
                    if !zone.parsed.isEmpty {
                        elevation(zone, at: index, scale: scale)
                    }
                }
            }
            .padding(CGFloat(gap))
        } else {
            Text(verbatim: appearance.string(sheet.drawable ? "draws.plan.tooLarge" : "draws.plan.noSheet"))
                .font(.face(sheet.textSize * type))
                .foregroundStyle(appearance.color(\.sheetInkTertiary))
                .padding(CGFloat(gap))
        }
    }

    private func elevation(_ zone: Zone, at index: Int, scale: Int) -> some View {
        let gap = sheet.gap * unit
        let factor = unit / Double(scale)
        let widths = zone.parsed.map { Double($0.width) * factor }
        let elevation = draws.setup.elevation
        let title = DrawsText.zone(zone, at: index, appearance) + " · " + appearance.format("draws.plan.scale", PlanEngine.scaleLabel(scale))
        let scene = SceneEngine.drawing(zone, elevation: elevation, look: draws.setup.look)
        return HStack(alignment: .top, spacing: CGFloat(gap)) {
            front(zone, title: title, widths: widths, factor: factor)
            if let scene {
                IsoFigure(marks: scene.marks.map { mark in
                              IsoMark(points: mark.points.map { CGPoint(x: $0.x * factor, y: $0.y * factor) }, tone: Self.tone(mark.kind))
                          },
                          width: scene.width * factor, height: scene.height * factor, stroke: sheet.thin * unit, fine: sheet.thin * unit)
                    .padding(.top, CGFloat(gap))
                    .opacity(shown(.view))
            }
        }
    }

    private static func tone(_ kind: SceneMarkKind) -> IsoTone {
        switch kind {
        case .top: .top
        case .front: .front
        case .side: .side
        case .line: .line
        }
    }

    private func front(_ zone: Zone, title: String, widths: [Double], factor: Double) -> some View {
        let gap = sheet.gap * unit
        let elevation = draws.setup.elevation
        return VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: title)
                .font(.face(sheet.titleSize * type, weight: Tokens.Weight.medium))
                .foregroundStyle(appearance.color(\.sheetInk))
                .lineLimit(1)
                .frame(height: CGFloat(gap), alignment: .topLeading)
            PlanFront(widths: widths, faces: DrawsText.faces(zone), worktop: Double(elevation.worktop) * factor,
                      carcass: Double(elevation.carcass) * factor, plinth: Double(elevation.plinth) * factor, stroke: sheet.thick * unit,
                      fine: sheet.thin * unit)
                .opacity(shown(.view))
            Group {
                DimensionChain(widths: widths, labels: zone.parsed.map { Format.number($0.width) }, height: gap, stroke: sheet.thin * unit,
                               textSize: sheet.labelSize * type)
                DimensionChain(widths: [widths.reduce(0, +)], labels: [Format.number(zone.total)], height: gap, stroke: sheet.thin * unit,
                               textSize: sheet.textSize * type, strong: true)
            }
            .opacity(shown(.dimensions))
        }
    }

    private func column(scale: Int?) -> some View {
        let gap = sheet.gap * unit
        return VStack(alignment: .leading, spacing: CGFloat(gap)) {
            logo
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: CGFloat(sheet.logoHeight * unit))
            VStack(alignment: .leading, spacing: CGFloat(gap)) {
                ForEach(DrawsText.lists(variant, setup: draws.setup, appearance).filter { !$0.lines.isEmpty }) { list in
                    VStack(alignment: .leading, spacing: CGFloat(gap / 2)) {
                        Text(verbatim: list.title.uppercased(with: appearance.locale))
                            .font(.face(sheet.labelSize * type, weight: Tokens.Weight.medium))
                            .foregroundStyle(appearance.color(\.sheetInkTertiary))
                        ForEach(Array(list.lines.enumerated()), id: \.offset) { _, line in
                            Text(verbatim: line)
                                .font(.face(sheet.textSize * type))
                                .foregroundStyle(appearance.color(\.sheetInk))
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .opacity(shown(.legend))
            Spacer(minLength: 0)
            TitleBlock(cells: DrawsText.cells(draws, variant, scale: scale, date: date, appearance), stamp: DrawsText.stamp(variant.stage, appearance),
                       labelSize: sheet.labelSize * type, textSize: sheet.textSize * type, stampSize: sheet.stampSize * type,
                       stroke: sheet.thin * unit, pad: gap / 2)
                .opacity(shown(.titleBlock))
        }
        .padding(CGFloat(gap))
    }

    @ViewBuilder
    private var logo: some View {
        if !sheet.logo.isEmpty, let image = NSImage(contentsOfFile: sheet.logo) {
            Image(nsImage: image).resizable().scaledToFit()
        } else {
            Color.clear
        }
    }
}
