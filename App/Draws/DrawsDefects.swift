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
        scan(draws, variant, names: names, layout: layout).map(\.defect)
    }

    static func shown(_ draws: DrawsState) -> [FoundDefect] {
        guard let variant = draws.current else { return [] }
        return scan(draws, variant, names: names(variant), layout: draws.packs.layout(draws.layout))
    }

    static func scan(_ draws: DrawsState, _ variant: Variant, names: [String], layout: DrawingLayout?) -> [FoundDefect] {
        var found = draws.packs.defects.map { FoundDefect(defect: .pack($0)) }
        switch draws.planGap {
        case .noSheet: return found + [FoundDefect(defect: .noSheet)]
        case .noZone: return found + [FoundDefect(defect: .empty)]
        case nil: break
        }
        let rows = variant.zones.enumerated().filter { !$0.element.parsed.isEmpty }
        let size = PlanEngine.rowSize(draws.setup.sheet, rows: rows.count)
        let look = SheetDrawing.current(draws)?.view ?? ViewSpec(kind: .iso)
        for (index, zone) in rows {
            let name = names[index]
            do {
                if let built = try PlanEngine.parts(zone, setup: draws.setup, packs: draws.packs, library: draws.library(), prefix: PlanEngine.prefix(index)) {
                    let named = Dictionary(built.parts.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
                    func words(_ ids: [String]) -> [String] {
                        ids.map { named[$0].flatMap { $0.isEmpty ? nil : $0 } ?? $0 }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
                    }
                    found += Diagnose.overlaps(built.parts).map { FoundDefect(defect: .overlap(zone: name, parts: $0), row: index, parts: words($0)) }
                    found += Diagnose.cycles(built.parts, spec: look).map { FoundDefect(defect: .cycle(zone: name, parts: $0), row: index, parts: words($0)) }
                }
                guard let drawn = try PlanSheet.drawing(draws, zone: zone, at: index, size: size, scale: draws.planScale, printed: true) else { continue }
                for placed in drawn.cells where !placed.fits {
                    let cell = Int(placed.id.dropFirst()).flatMap { layout?.cells.indices.contains($0) == true ? layout?.cells[$0] : nil }
                    found.append(FoundDefect(defect: .misfit(zone: name, view: cell?.view.rawValue ?? placed.id), row: index))
                }
                found += drawn.defects.map { FoundDefect(defect: .drawing(zone: name, note: $0), row: index) }
            } catch {
                found.append(FoundDefect(defect: .failed(zone: name, reason: String(describing: error)), row: index))
            }
        }
        return found
    }
}

struct FoundDefect {
    let defect: DrawsDefect
    var row: Int?
    var parts: [String] = []
}

struct DefectInputs: Equatable {
    let variant: Variant?
    let layout: String?
    let style: DrawingStyle?
}
