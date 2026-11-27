import Observation
import Shell

enum ToastSource: Hashable, CaseIterable {
    case area
    case assistant
    case settings
}

struct ToastSlot: Equatable {
    let source: ToastSource
    let lane: LaneKind
}

@MainActor
@Observable
final class ToastRail {
    private(set) var slots: [ToastSlot] = []

    func arrive(_ source: ToastSource, in lane: LaneKind) {
        slots.removeAll { $0.source == source }
        slots.append(ToastSlot(source: source, lane: lane))
    }

    func order(in lane: LaneKind) -> [ToastSource] {
        let placed = slots.filter { $0.lane == lane }.map(\.source)
        guard lane == Self.unplaced else { return placed }
        return ToastSource.allCases.filter { source in !slots.contains { $0.source == source } } + placed
    }

    private static let unplaced = LaneKind.trailing
}
