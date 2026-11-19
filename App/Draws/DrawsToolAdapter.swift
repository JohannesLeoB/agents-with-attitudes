import Assistant
import Core
import Draws
import Foundation

@MainActor
final class DrawsToolAdapter: DrawsPort {
    weak var draws: DrawsState?
    var zoneName: (Int) -> String = { String($0 + 1) }

    func view() async -> DrawsView? {
        draws.map(view)
    }

    func apply(_ edit: DrawsEdit) async -> DrawsView? {
        guard let draws else { return nil }
        switch edit {
        case .shorthand(let text): draws.replaceSegments(text)
        case .place(let code, let width, let place):
            let cabinet = draws.library().first { $0.code == code }
            draws.insertSegment(width: width ?? cabinet.map(draws.width(of:)) ?? 0, code: cabinet?.code ?? "", at: place)
        case .width(let index, let width): draws.setWidth(width, at: index)
        case .move(let source, let target): draws.moveSegment(from: source, to: target)
        case .duplicate(let index): draws.duplicateSegment(at: index)
        case .remove(let index): draws.removeSegment(at: index)
        case .zone(let index): draws.selectZone(index)
        case .addZone: draws.addZone()
        case .cabinet(let index, let change): tailor(draws, at: index, change)
        case .reset(let index): draws.resetCabinet(at: index)
        case .material(let part, let option): material(draws, part: part, option: option)
        }
        return view(draws)
    }

    func plan() async -> DrawsPlanView? {
        draws.flatMap(plan)
    }

    func change(_ change: DrawsPlanChange) async -> DrawsPlanView? {
        guard let draws else { return nil }
        if let layout = change.layout { draws.choose(layout: layout) }
        if let stage = change.stage.flatMap(Stage.init(rawValue:)) { draws.stage = stage }
        if change.azimuth != nil || change.elevation != nil || change.accent != nil, var style = SheetDrawing.current(draws) {
            if let azimuth = change.azimuth { style.azimuth = Self.clamp(azimuth, DrawingStyle.azimuthRange) }
            if let elevation = change.elevation { style.elevation = Self.clamp(elevation, DrawingStyle.elevationRange) }
            if let accent = change.accent { style.accent = accent.isEmpty ? nil : accent }
            draws.restyle(style)
        }
        draws.editor = .plan
        return plan(draws)
    }

    private func tailor(_ draws: DrawsState, at index: Int, _ change: DrawsCabinetChange) {
        if let kind = change.type.flatMap(CabinetKind.init(rawValue:)) { draws.setType(kind, at: index) }
        if let split = change.split.flatMap(Split.init(name:)) { draws.setSplit(split, at: index) }
        if let hinge = change.hinge.flatMap(HingeSide.init(rawValue:)) { draws.setHinge(hinge, at: index) }
        if let height = change.height { draws.setHeight(height, at: index) }
        if let depth = change.depth { draws.setDepth(depth, at: index) }
    }

    private func material(_ draws: DrawsState, part: String, option: String) {
        guard let part = MaterialPart(rawValue: part) else { return }
        if part == .plinth && option == DrawsMaterialInfo.followFront {
            draws.followFront()
        } else {
            draws.choose(part, material: option == DrawsMaterialInfo.none ? nil : option)
        }
    }

    private static func clamp(_ value: Double, _ range: DrawingRange) -> Double {
        min(max(value, range.low), range.high)
    }

    private func view(_ draws: DrawsState) -> DrawsView {
        let names = draws.zones.enumerated().map { $0.element.name.isEmpty ? zoneName($0.offset) : $0.element.name }
        let size = { (value: Int?) in value.map(Format.number) ?? Self.dash }
        let pack = draws.packs.kitchen
        let library = draws.library()
        return DrawsView(zone: names.indices.contains(draws.selectedZone) ? names[draws.selectedZone] : "", zones: names,
                         shorthand: draws.shorthand, segments: draws.segments.indices.map { index in
                             let segment = draws.segments[index]
                             let box = draws.box(at: index)
                             let fronts = draws.zone.map { PlanEngine.leaves($0, at: index, packs: draws.packs, library: library) } ?? []
                             return DrawsSegmentInfo(width: segment.width, code: segment.code, type: draws.cabinet(at: index)?.kind.rawValue ?? "",
                                                     height: box.map { Int($0.height.rounded()) }, depth: box.map { Int($0.depth.rounded()) },
                                                     split: draws.zone?.override(at: index).split?.name ?? "", hinge: draws.hinge(at: index)?.rawValue ?? "",
                                                     fronts: fronts.map(Self.front))
                         },
                         selected: draws.selectedSegment,
                         library: library.map { cabinet in
                             DrawsCabinetInfo(name: cabinet.name, code: cabinet.code, kind: cabinet.kind, width: cabinet.width,
                                              size: size(cabinet.width) + " × " + size(cabinet.height) + " × " + size(cabinet.depth),
                                              library: cabinet.library)
                         },
                         types: DrawsText.kinds(draws).map { kind, name in
                             let own = pack?.kinds[kind.rawValue]
                             return DrawsTypeInfo(type: kind.rawValue, name: name,
                                                  size: [own?.width, own?.height, own?.depth].map { size($0.map { Int($0.rounded()) }) }
                                                      .joined(separator: " × ") + " mm")
                         },
                         splits: pack.map { PlanEngine.splits($0).map(\.name) } ?? [],
                         materials: MaterialPart.allCases.map { part in
                             let follows = part == .plinth && draws.plinthLikeFront
                             return DrawsMaterialInfo(part: part.rawValue,
                                                      option: follows ? DrawsMaterialInfo.followFront : draws.current?.materials[part.rawValue] ?? "")
                         },
                         options: draws.setup.materials.map { DrawsOptionInfo(id: $0.id, name: $0.name) },
                         heights: pack.map { Self.heights($0) } ?? "",
                         unsettled: draws.packs.values.values.filter { !$0.decided }.sorted { $0.path < $1.path }.map { value in
                             DrawsSettingInfo(path: value.path, value: value.value, status: value.status.rawValue,
                                              source: [value.layer, value.evidence].filter { !$0.isEmpty }.joined(separator: ", "))
                         })
    }

    private static func heights(_ pack: KitchenSetup) -> String {
        [("plinth", pack.heights.plinth), ("carcass", pack.heights.cabinet), ("worktop", pack.heights.worktop)]
            .map { $0.0 + " " + Format.number(Int($0.1.rounded())) }.joined(separator: ", ") + " mm"
    }

    private static func front(_ leaf: FrontLeaf) -> String {
        [leaf.type.rawValue, leaf.hinge?.rawValue ?? "", Format.number(Int(leaf.width.rounded())) + " × " + Format.number(Int(leaf.height.rounded()))]
            .filter { !$0.isEmpty }.joined(separator: " ")
    }

    private func plan(_ draws: DrawsState) -> DrawsPlanView? {
        guard let variant = draws.current else { return nil }
        let sheet = draws.setup.sheet
        let style = SheetDrawing.current(draws)
        let layout = draws.packs.layout(draws.layout)
        let names = variant.zones.enumerated().map { $0.element.name.isEmpty ? zoneName($0.offset) : $0.element.name }
        let fronts = PlanEngine.fronts(variant, setup: draws.setup, packs: draws.packs, library: draws.library()).map { front in
            DrawsFrontInfo(id: front.id, zone: names.indices.contains(front.zone) ? names[front.zone] : "", cabinet: front.cabinet, name: front.name)
        }
        return DrawsPlanView(variant: variant.letter, stage: variant.stage.rawValue, stages: Stage.allCases.map(\.rawValue), sheet: sheet.name,
                             format: sheet.format,
                             size: Format.number(Int(sheet.width.rounded())) + " × " + Format.number(Int(sheet.height.rounded())) + " mm",
                             scale: PlanEngine.scaleLabel(draws.planScale), layout: layout?.id ?? "",
                             layouts: draws.packs.layouts.map { DrawsLayoutInfo(id: $0.id, views: $0.cells.map(\.view.rawValue)) },
                             comparing: draws.comparing, azimuth: Int((style?.azimuth ?? 0).rounded()), elevation: Int((style?.elevation ?? 0).rounded()),
                             accent: style?.accent ?? "", fronts: fronts, defects: defects(draws, variant, names: names, layout: layout))
    }

    private func defects(_ draws: DrawsState, _ variant: Variant, names: [String], layout: DrawingLayout?) -> [DrawsDefect] {
        var found = draws.packs.defects.map(DrawsDefect.pack)
        guard draws.setup.sheet.drawable, draws.packs.drawable else { return found + [.noSheet] }
        let rows = variant.zones.enumerated().filter { !$0.element.parsed.isEmpty }
        guard !rows.isEmpty else { return found + [.empty] }
        let size = PlanEngine.rowSize(draws.setup.sheet, rows: rows.count)
        let look = SheetDrawing.current(draws)?.view ?? ViewSpec(kind: .iso)
        for (index, zone) in rows {
            let name = names[index]
            do {
                if let built = try PlanEngine.parts(zone, setup: draws.setup, packs: draws.packs, library: draws.library(), prefix: PlanEngine.prefix(index)) {
                    found += Diagnose.overlaps(built.parts).map { DrawsDefect.overlap(zone: name, parts: $0) }
                    found += Diagnose.cycles(built.parts, spec: look).map { DrawsDefect.cycle(zone: name, parts: $0) }
                }
                guard let drawn = try PlanSheet.drawing(draws, zone: zone, at: index, size: size, scale: draws.planScale, printed: true) else { continue }
                for placed in drawn.cells where !placed.fits {
                    let cell = Int(placed.id.dropFirst()).flatMap { layout?.cells.indices.contains($0) == true ? layout?.cells[$0] : nil }
                    found.append(.misfit(zone: name, view: cell?.view.rawValue ?? placed.id))
                }
                found += drawn.defects.filter { !$0.hasPrefix(Self.boardDefect) }.map { DrawsDefect.drawing(zone: name, note: $0) }
            } catch {
                found.append(.failed(zone: name, reason: String(describing: error)))
            }
        }
        return found
    }

    private static let boardDefect = "board."
    private static let dash = "\u{2013}"
}
