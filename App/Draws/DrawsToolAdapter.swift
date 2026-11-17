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
        case .insert(let width, let code, let place): draws.insertSegment(width: width, code: code, at: place)
        case .width(let index, let width): draws.setWidth(width, at: index)
        case .move(let source, let target): draws.moveSegment(from: source, to: target)
        case .duplicate(let index): draws.duplicateSegment(at: index)
        case .remove(let index): draws.removeSegment(at: index)
        case .zone(let index): draws.selectZone(index)
        case .addZone: draws.addZone()
        case .type(let index, let type): CabinetKind(rawValue: type).map { draws.setType($0, at: index) }
        case .division(let index, let division): Split(name: division).map { draws.setSplit($0, at: index) }
        case .hinge(let index, let side): HingeSide(rawValue: side).map { draws.setHinge($0, at: index) }
        case .height(let index, let height): draws.setHeight(height, at: index)
        case .depth(let index, let depth): draws.setDepth(depth, at: index)
        case .reset(let index): draws.resetCabinet(at: index)
        }
        return view(draws)
    }

    private func view(_ draws: DrawsState) -> DrawsView {
        let names = draws.zones.enumerated().map { $0.element.name.isEmpty ? zoneName($0.offset) : $0.element.name }
        let size = { (value: Int?) in value.map(Format.number) ?? "\u{2013}" }
        return DrawsView(zone: names.indices.contains(draws.selectedZone) ? names[draws.selectedZone] : "", zones: names,
                         shorthand: draws.shorthand, segments: draws.segments.indices.map { index in
                             let segment = draws.segments[index]
                             let box = draws.box(at: index)
                             return DrawsSegmentInfo(width: segment.width, code: segment.code, type: draws.cabinet(at: index)?.kind.rawValue ?? "",
                                                     height: box.map { Int($0.height.rounded()) }, depth: box.map { Int($0.depth.rounded()) },
                                                     division: draws.zone?.override(at: index).split ?? "", hinge: draws.hinge(at: index)?.rawValue ?? "")
                         },
                         selected: draws.selectedSegment,
                         library: draws.library().map { cabinet in
                             DrawsCabinetInfo(name: cabinet.name, code: cabinet.code, kind: cabinet.kind, width: cabinet.width,
                                              size: size(cabinet.width) + " × " + size(cabinet.height) + " × " + size(cabinet.depth),
                                              library: cabinet.library)
                         },
                         types: Dictionary(uniqueKeysWithValues: DrawsText.kinds(draws).map { ($0.kind.rawValue, $0.name) }),
                         divisions: draws.packs.kitchen.map { PlanEngine.splits($0).map(\.name) } ?? [])
    }
}
