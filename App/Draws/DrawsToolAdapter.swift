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
        }
        return view(draws)
    }

    private func view(_ draws: DrawsState) -> DrawsView {
        let names = draws.zones.enumerated().map { $0.element.name.isEmpty ? zoneName($0.offset) : $0.element.name }
        let size = { (value: Int?) in value.map(Format.number) ?? "\u{2013}" }
        return DrawsView(zone: names.indices.contains(draws.selectedZone) ? names[draws.selectedZone] : "", zones: names,
                         shorthand: draws.shorthand, segments: draws.segments.map { DrawsSegmentInfo(width: $0.width, code: $0.code) },
                         selected: draws.selectedSegment,
                         library: draws.library().map { cabinet in
                             DrawsCabinetInfo(name: cabinet.name, code: cabinet.code, kind: cabinet.kind, width: cabinet.width,
                                              size: size(cabinet.width) + " × " + size(cabinet.height) + " × " + size(cabinet.depth),
                                              library: cabinet.library)
                         })
    }
}
