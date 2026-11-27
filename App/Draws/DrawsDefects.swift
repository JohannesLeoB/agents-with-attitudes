import Assistant
import Core
import Draws
import Foundation

@MainActor
enum DrawsDefects {
    static func find(_ draws: DrawsState) -> [DrawsDefect] {
        guard let variant = draws.current else { return [] }
        return find(draws, variant, names: names(variant), layout: draws.packs.layout(draws.layout))
    }

    static func names(_ variant: Variant) -> [String] {
        variant.zones.enumerated().map { $0.element.label(at: $0.offset) }
    }

    static func find(_ draws: DrawsState, _ variant: Variant, names: [String], layout: DrawingLayout?) -> [DrawsDefect] {
        var found = draws.packs.defects.map(DrawsDefect.pack)
        switch draws.planGap {
        case .noSheet: return found + [.noSheet]
        case .noZone: return found + [.empty]
        case nil: break
        }
        let rows = variant.zones.enumerated().filter { !$0.element.parsed.isEmpty }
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
                found += drawn.defects.map { DrawsDefect.drawing(zone: name, note: $0) }
            } catch {
                found.append(.failed(zone: name, reason: String(describing: error)))
            }
        }
        return found
    }
}
