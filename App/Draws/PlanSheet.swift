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
        let scale = draws.planScale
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
        let rows = Array(variant.zones.enumerated()).filter { !$0.element.parsed.isEmpty }
        if draws.planReady, !rows.isEmpty {
            let size = PlanEngine.rowSize(sheet, rows: rows.count)
            VStack(alignment: .leading, spacing: CGFloat(gap)) {
                ForEach(rows, id: \.element.id) { index, zone in
                    VStack(alignment: .leading, spacing: 0) {
                        note(DrawsText.zone(zone, at: index, appearance), size: sheet.titleSize, weight: Tokens.Weight.medium, tone: \.sheetInk)
                            .frame(height: CGFloat(gap), alignment: .topLeading)
                        zoneDrawing(zone, at: index, size: size, scale: scale)
                            .frame(width: CGFloat(Double(size.width) * unit), height: CGFloat(Double(size.height) * unit), alignment: .topLeading)
                    }
                }
            }
            .padding(CGFloat(gap))
        } else {
            note(appearance.string(sheet.drawable && draws.packs.drawable ? "draws.plan.tooLarge" : "draws.plan.noSheet"), size: sheet.textSize,
                 weight: Tokens.Weight.regular, tone: \.sheetInkTertiary)
                .padding(CGFloat(gap))
        }
    }

    @ViewBuilder
    private func zoneDrawing(_ zone: Zone, at index: Int, size: CGSize, scale: Int?) -> some View {
        let style = SheetDrawing.current(draws)
        let made = Result {
            try PlanEngine.drawing(zone, setup: draws.setup, packs: draws.packs, library: draws.library(), prefix: PlanEngine.prefix(index),
                                   layout: draws.layout, size: size, scale: scale.map(Double.init),
                                   look: style?.view ?? ViewSpec(kind: .iso), style: style.flatMap { own in draws.packs.ci.map { own.iso($0.iso) } },
                                   dimensions: printed || !draws.isHidden(.dimensions), fonts: SheetDrawing.fonts)
        }
        switch made {
        case .success(let drawn?):
            SheetDrawing(sheet: drawn, unit: unit, pick: printed ? nil : { id in accent(id) })
                .opacity(shown(.view))
        case .success(nil):
            Color.clear
        case .failure(let error):
            note(appearance.format("draws.plan.drawingFailed", String(describing: error)), size: sheet.textSize, weight: Tokens.Weight.regular,
                 tone: \.sheetInkTertiary)
        }
    }

    private func accent(_ id: String) {
        guard let variant = draws.current,
              PlanEngine.fronts(variant, setup: draws.setup, packs: draws.packs, library: draws.library()).contains(where: { $0.id == id }),
              var style = SheetDrawing.current(draws) else { return }
        style.accent = style.accent == id ? nil : id
        draws.style = style
    }

    private func note(_ text: String, size: Double, weight: Int, tone: KeyPath<Colors, ColorValue>) -> some View {
        Text(verbatim: text)
            .font(.face(size * type, weight: weight))
            .foregroundStyle(appearance.color(tone))
            .lineLimit(2)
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
