import Chrome
import Design
import Draws
import Shell
import SwiftUI

extension PartsSheet {
    var drawingParts: [Part] {
        [segmentTile, planFront, sheetDrawing, isoFigure, dimensionChain, titleBlock, sheetPaper, priceBand, variantPanel, dotCanvas, factGrid,
         stackGlyph]
    }

    static func figure(_ code: String) -> [IsoFace] {
        let file = Bundle.main.url(forResource: "draws_setup", withExtension: "json")
        let setup = DrawingSetupStore.load(file)
        let packs = DrawingSetupStore.packs(file)
        let library = PlanEngine.packLibrary(packs.kitchen)
        guard let cabinet = library.first(where: { $0.code == code }), let width = PlanEngine.width(cabinet, packs: packs) else { return [] }
        return CabinetFigure.faces(PlanEngine.figure(String(width) + cabinet.code, setup: setup, packs: packs, library: library))
    }

    private var isoFigure: Part {
        let side = Tokens.Size.pictureGridMinimum
        return Part(name: "IsoFigure", group: "drawing", variants: ["base", "tall", "wall", "dishwasher"].map { code in
            let faces = PartsSheet.figure(code)
            return variant(code, ["cabinet": code, "faces": String(faces.count)], width: side, height: side) { IsoFigure(faces: faces) }
        } + [variant("empty", ["faces": "0"], width: side, height: side) { IsoFigure(faces: []) }])
    }

    static func leaves(_ code: String, split: Split) -> SegmentFace {
        let file = Bundle.main.url(forResource: "draws_setup", withExtension: "json")
        let packs = DrawingSetupStore.packs(file)
        let library = PlanEngine.packLibrary(packs.kitchen)
        guard let cabinet = library.first(where: { $0.code == code }), let width = PlanEngine.width(cabinet, packs: packs) else { return .leaves([]) }
        let zone = Zone(segments: String(width) + cabinet.code, overrides: [CabinetOverride(split: split)])
        return DrawsText.face(PlanEngine.leaves(zone, at: 0, packs: packs, library: library))
    }

    private var faces: [SegmentFace] {
        [.door, .sink, .appliance, .drawers(sample.drawers), .fitted([.drawers(sample.drawers - 1), .open, .shelves(1)])]
    }

    private var segmentTile: Part {
        let named = Array(zip(sample.segments, faces))
        let plain = named.map { label, face in
            variant(PartsSheet.faceName(face), ["face": PartsSheet.faceName(face)], width: sample.segmentWidth, height: Tokens.Size.segmentHeight) {
                SegmentTile(face: face, label: text(label), help: text(label), selected: false, action: {})
            }
        }
        let leaves = [("door", Split.door), ("pair", Split.pair), ("drawerdoor", Split.drawerDoor)].map { name, split in
            variant("leaves." + name, ["face": "leaves", "split": split.name], width: sample.segmentWidth, height: Tokens.Size.segmentHeight) {
                SegmentTile(face: PartsSheet.leaves("base", split: split), label: text(name), help: text(name), selected: false, action: {})
            }
        }
        return Part(name: "SegmentTile", group: "drawing", variants: plain + leaves + [
            variant("selected", ["face": "drawers", "selected": "true"], width: sample.segmentWidth, height: Tokens.Size.segmentHeight) {
                SegmentTile(face: faces[faces.count - 2], label: text(sample.segments[faces.count - 2]), help: text(sample.stage), selected: true, action: {})
            }
        ])
    }

    static func faceName(_ face: SegmentFace) -> String {
        switch face {
        case .door: "door"
        case .sink: "sink"
        case .appliance: "appliance"
        case .drawers: "drawers"
        case .fitted: "fitted"
        case .leaves: "leaves"
        }
    }

    private var planValues: [String: String] {
        let plan = sample.plan
        return ["widths": plan.widths.map(PartsSheet.points).joined(separator: ", "), "worktop": PartsSheet.points(plan.worktop),
                "cabinet": PartsSheet.points(plan.cabinet), "plinth": PartsSheet.points(plan.plinth), "stroke": PartsSheet.points(plan.stroke),
                "fine": PartsSheet.points(plan.fine)]
    }

    private func front(marked: Set<Int> = []) -> some View {
        let plan = sample.plan
        return PlanFront(widths: plan.widths, faces: Array(faces.prefix(plan.widths.count)), worktop: plan.worktop, cabinet: plan.cabinet,
                         plinth: plan.plinth, stroke: plan.stroke, fine: plan.fine, marked: marked)
    }

    private func chain(strong: Bool = false) -> some View {
        let plan = sample.plan
        return DimensionChain(widths: plan.widths, labels: plan.labels, height: plan.chain, stroke: plan.fine, textSize: plan.textSize, strong: strong)
    }

    private var planFront: Part {
        Part(name: "PlanFront", group: "drawing", variants: [
            variant("rest", planValues, ground: \.sheet) { front() },
            variant("marked", planValues.merging(["marked": "1"]) { $1 }, ground: \.sheet) { front(marked: [1]) }
        ])
    }

    private var sheetDrawing: Part {
        let iso = sample.iso
        let file = Bundle.main.url(forResource: "draws_setup", withExtension: "json")
        let setup = DrawingSetupStore.load(file)
        let packs = DrawingSetupStore.packs(file)
        let style = SheetDrawing.defaults(setup, packs)
        let variants = packs.layouts.map { layout in
            let drawn = try? PlanEngine.drawing(Zone(segments: iso.segments), setup: setup, packs: packs, prefix: PlanEngine.prefix(0), layout: layout.id,
                                                size: PlanEngine.rowSize(setup.sheet, rows: 1), scale: nil, look: style?.view ?? ViewSpec(kind: .iso),
                                                style: style.flatMap { own in packs.ci.map { own.iso($0.iso) } }, dimensions: true, fonts: SheetDrawing.fonts)
            return variant(layout.id, ["segments": iso.segments, "unit": PartsSheet.points(iso.scale), "layout": layout.id], ground: \.sheet) {
                if let sheet = drawn ?? nil {
                    SheetDrawing(sheet: sheet, unit: iso.scale)
                }
            }
        }
        var lit = style
        let zone = Zone(segments: iso.segments)
        lit?.accent = PlanEngine.fronts(Draws.Variant(letter: "", zones: [zone]), setup: setup, packs: packs).first?.id
        let accented = try? PlanEngine.drawing(zone, setup: setup, packs: packs, prefix: PlanEngine.prefix(0), size: PlanEngine.rowSize(setup.sheet, rows: 1),
                                               scale: nil, look: lit?.view ?? ViewSpec(kind: .iso),
                                               style: lit.flatMap { own in packs.ci.map { own.iso($0.iso) } }, dimensions: true, fonts: SheetDrawing.fonts)
        let accent = variant("accent", ["segments": iso.segments, "accent": lit?.accent ?? ""], ground: \.sheet) {
            if let sheet = accented ?? nil {
                SheetDrawing(sheet: sheet, unit: iso.scale)
            }
        }
        let words = setup.words
        let library = sample.library.cabinets.map { own in
            Draws.LibraryCabinet(id: own.code, name: own.name, code: own.code, groupName: own.art, mount: words.mount(own.art), width: own.width, height: nil,
                                 depth: nil, fronts: words.fronts(own.fronts), appliance: "", library: words.pack)
        }
        let shelf = try? PlanEngine.drawing(Zone(segments: sample.library.segments), setup: setup, packs: packs, library: library,
                                            prefix: PlanEngine.prefix(0), size: PlanEngine.rowSize(setup.sheet, rows: 1), scale: nil,
                                            look: style?.view ?? ViewSpec(kind: .iso), style: style.flatMap { own in packs.ci.map { own.iso($0.iso) } },
                                            dimensions: true, fonts: SheetDrawing.fonts)
        let libraryVariant = variant("library", ["segments": sample.library.segments], ground: \.sheet) {
            if let sheet = shelf ?? nil {
                SheetDrawing(sheet: sheet, unit: iso.scale)
            }
        }
        return Part(name: "SheetDrawing", group: "drawing", variants: variants + [accent, libraryVariant])
    }

    private var dimensionChain: Part {
        let values = ["labels": sample.plan.labels.joined(separator: ", "), "height": PartsSheet.points(sample.plan.chain),
                      "textSize": PartsSheet.points(sample.plan.textSize)]
        return Part(name: "DimensionChain", group: "drawing", variants: [
            variant("rest", values, ground: \.sheet) { chain() },
            variant("strong", values.merging(["strong": "true"]) { $1 }, ground: \.sheet) { chain(strong: true) }
        ])
    }

    private var cells: [TitleCell] { sample.titleCells.map { TitleCell(id: $0.id, label: $0.label, value: $0.value, wide: $0.wide) } }

    private func block() -> some View {
        let paper = sample.paper
        return TitleBlock(cells: cells, stamp: sample.stamp, labelSize: paper.labelSize, textSize: paper.textSize, stampSize: paper.stampSize,
                          stroke: paper.stroke, pad: paper.pad)
    }

    private var titleBlock: Part {
        Part(name: "TitleBlock", group: "drawing", variants: [
            variant("rest", ["cells": String(cells.count), "stamp": sample.stamp], width: lane / 2 + Raster.textEdge, ground: \.sheet) { block() }
        ])
    }

    private func paper(lifted: Bool) -> some View {
        let paper = sample.paper
        return SheetPaper(width: paper.width, height: paper.height, margin: paper.margin, stroke: paper.stroke, lifted: lifted) {
            HStack(alignment: .bottom, spacing: CGFloat(paper.margin)) {
                VStack(alignment: .leading, spacing: CGFloat(paper.pad)) {
                    front()
                    chain()
                }
                .fixedSize()
                block()
            }
            .padding(CGFloat(paper.margin))
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }

    private var sheetPaper: Part {
        let values = ["width": PartsSheet.points(sample.paper.width), "height": PartsSheet.points(sample.paper.height),
                      "margin": PartsSheet.points(sample.paper.margin)]
        return Part(name: "SheetPaper", group: "drawing", variants: [
            variant("printed", values.merging(["lifted": "false"]) { $1 }, ground: \.well) { paper(lifted: false) },
            variant("lifted", values.merging(["lifted": "true"]) { $1 }, ground: \.well) { paper(lifted: true) }
        ])
    }

    private var priceBand: Part {
        Part(name: "PriceBand", group: "drawing", variants: [
            variant("rest", ["start": PartsSheet.points(sample.priceStart), "share": PartsSheet.points(sample.priceShare)], width: lane) {
                PriceBand(from: text(sample.priceFrom), note: text(sample.priceNote), to: text(sample.priceTo), start: sample.priceStart,
                          share: sample.priceShare)
            }
        ])
    }

    private var variantPanel: Part {
        let width = sample.plan.widths.reduce(0, +) + Tokens.Spacing.step16 * 2
        return Part(name: "VariantPanel", group: "drawing", variants: [
            variant("rest", ["title": sample.variant, "stage": sample.stage, "width": PartsSheet.points(width)], ground: \.well) {
                VariantPanel(title: text(sample.variant), stage: text(sample.stage), meta: text(sample.variantMeta), width: width) {
                    VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                        front()
                        chain()
                    }
                }
            }
        ])
    }

    private var dotCanvas: Part {
        Part(name: "DotCanvas", group: "drawing", variants: [
            variant("rest", ["content": "PlanFront"], width: lane, height: lane / 2) { DotCanvas { front() } }
        ])
    }

    private var factGrid: Part {
        let items = sample.facts.enumerated().map { FactGridItem(id: String($0.offset), label: text($0.element.label), value: text($0.element.value)) }
        return Part(name: "FactGrid", group: "fields", variants: [
            variant("rest", ["items": String(items.count)], width: lane) { FactGrid(items: items) }
        ])
    }

    private var stackGlyph: Part {
        Part(name: "StackGlyph", group: "marks", variants: [
            variant("shut", ["open": "false", "flap": "true"]) { Themed { StackGlyph(open: false, flap: true).foregroundStyle($0.color(\.inkTertiary)) } },
            variant("open", ["open": "true", "flap": "true"]) { Themed { StackGlyph(open: true, flap: true).foregroundStyle($0.color(\.inkTertiary)) } },
            variant("plain", ["open": "false", "flap": "false"]) {
                Themed { StackGlyph(open: false, flap: false).foregroundStyle($0.color(\.inkTertiary)) }
            }
        ])
    }
}
