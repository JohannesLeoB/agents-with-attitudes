import CoreGraphics
import Core
import Design
import Foundation

struct DragHit<State> {
    let state: State
    let index: Int
    let distance: CGFloat
}

enum DragChoice<Target: Hashable>: Hashable {
    case far
    case slot(Int)
    case target(Target)

    var slot: Int? {
        if case .slot(let index) = self { return index }
        return nil
    }

    var target: Target? {
        if case .target(let target) = self { return target }
        return nil
    }
}

struct DragReach: Equatable {
    var targetEnter: CGFloat
    var targetExit: CGFloat
    var slotEnter: CGFloat
    var slotExit: CGFloat
    var stickiness: CGFloat

    static let standard = DragReach(targetEnter: CGFloat(Tokens.Size.dropEnter), targetExit: CGFloat(Tokens.Size.dropExit),
                                    slotEnter: CGFloat(Tokens.Size.reorderReachEnter), slotExit: CGFloat(Tokens.Size.reorderReachExit),
                                    stickiness: CGFloat(Tokens.Size.reorderStickiness))
}

enum DragTempo: CaseIterable {
    case calm, natural, brisk

    init(_ tempo: GaitTempo) {
        switch tempo {
        case .calm: self = .calm
        case .natural: self = .natural
        case .brisk: self = .brisk
        }
    }

    var factor: Double {
        switch self {
        case .calm: Tokens.Ratio.tempoCalm
        case .natural: 1
        case .brisk: Tokens.Ratio.tempoBrisk
        }
    }
}

extension DragModel {
    static func choose<Target: Hashable>(pointer: CGPoint, center: CGPoint, slots: [(slot: Int, anchor: CGPoint)],
                                         targets: [(target: Target, frame: CGRect)], previous: DragChoice<Target>,
                                         reach: DragReach = .standard) -> DragChoice<Target> {
        if let target = target(under: pointer, among: targets, previous: previous.target, reach: reach) { return .target(target) }
        guard let slot = slot(near: center, among: slots, previous: previous.slot, reach: reach) else { return .far }
        return .slot(slot)
    }

    static func target<Target: Hashable>(under pointer: CGPoint, among targets: [(target: Target, frame: CGRect)],
                                         previous: Target?, reach: DragReach) -> Target? {
        if let previous, let held = targets.first(where: { $0.target == previous }),
           held.frame.insetBy(dx: -reach.targetExit, dy: -reach.targetExit).contains(pointer),
           !targets.contains(where: { $0.target != previous && $0.frame.contains(pointer) }) {
            return previous
        }
        return closestRect(targets.map { (state: $0.target, frame: $0.frame) }, to: pointer, snapRadius: reach.targetEnter)?.state
    }

    static func slot(near center: CGPoint, among slots: [(slot: Int, anchor: CGPoint)], previous: Int?, reach: DragReach) -> Int? {
        guard var best = closest(slots.map { (state: $0.slot, anchor: $0.anchor) }, to: center) else { return nil }
        if let previous, let held = slots.first(where: { $0.slot == previous }) {
            let distance = hypot(held.anchor.x - center.x, held.anchor.y - center.y)
            if distance - reach.stickiness < best.distance { best = DragHit(state: previous, index: best.index, distance: distance) }
        }
        return best.distance < (previous == nil ? reach.slotEnter : reach.slotExit) ? best.state : nil
    }

    static func moving<ID: Equatable>(_ id: ID, in list: [ID], to slot: Int) -> [ID] {
        var rest = list.filter { $0 != id }
        guard rest.count < list.count else { return list }
        rest.insert(id, at: min(max(slot, 0), rest.count))
        return rest
    }

    static func placing<ID: Hashable>(_ visible: [ID], into full: [ID]) -> [ID] {
        let shown = Set(visible)
        var next = visible.filter(Set(full).contains).makeIterator()
        return full.map { shown.contains($0) ? next.next() ?? $0 : $0 }
    }

    static func paced(_ spring: SpringMotion, _ tempo: DragTempo) -> SpringMotion {
        SpringMotion(response: spring.response * tempo.factor, dampingFraction: spring.dampingFraction)
    }
}

enum DragModel {
    static func closest<State>(_ candidates: [(state: State, anchor: CGPoint)], to pointer: CGPoint, snapRadius: CGFloat? = nil) -> DragHit<State>? {
        var best: DragHit<State>?
        for (index, candidate) in candidates.enumerated() {
            let distance = hypot(candidate.anchor.x - pointer.x, candidate.anchor.y - pointer.y)
            if let snapRadius, distance > snapRadius { continue }
            if best == nil || distance < best!.distance { best = DragHit(state: candidate.state, index: index, distance: distance) }
        }
        return best
    }

    static func closestRect<State>(_ targets: [(state: State, frame: CGRect)], to pointer: CGPoint, snapRadius: CGFloat = 0) -> DragHit<State>? {
        var best: DragHit<State>?
        for (index, target) in targets.enumerated() {
            let dx = max(target.frame.minX - pointer.x, 0, pointer.x - target.frame.maxX)
            let dy = max(target.frame.minY - pointer.y, 0, pointer.y - target.frame.maxY)
            let distance = hypot(dx, dy)
            if distance > snapRadius { continue }
            if best == nil || distance < best!.distance { best = DragHit(state: target.state, index: index, distance: distance) }
        }
        return best
    }

    static func isFar<State>(_ hit: DragHit<State>?, gap: CGFloat) -> Bool {
        guard let hit else { return true }
        return hit.distance > gap
    }

    static func inOrder(_ values: [Double]) -> Bool {
        zip(values, values.dropFirst()).allSatisfy { $0 <= $1 }
    }

    static func elasticOut(_ t: Double) -> Double {
        let x = min(max(t, 0), 1)
        if x == 0 || x == 1 { return x }
        let c4 = (2 * Double.pi) / 3
        return pow(2, -10 * x) * sin((x * 10 - 0.75) * c4) + 1
    }

    static func cubicOut(_ t: Double) -> Double {
        let x = min(max(t, 0), 1)
        return 1 - pow(1 - x, 3)
    }
}

enum ScrubModel {
    static func delta(dx: CGFloat, pixelsPerStep: CGFloat = 6, curve: Double = 1.35) -> Int {
        guard pixelsPerStep > 0 else { return 0 }
        let steps = abs(Double(dx)) / Double(pixelsPerStep)
        guard steps >= 1 else { return 0 }
        let scaled = Int(pow(steps, curve).rounded(.down))
        return dx < 0 ? -scaled : scaled
    }

    static func constrained(_ delta: Int, current: Int, lower: Int = 0, upper: Int = 1_000_000) -> Int {
        min(max(current + delta, lower), upper) - current
    }
}

struct RangeTrack: Equatable {
    var width: CGFloat
    var maximum: Int
    var step: Int = 1

    func value(at x: CGFloat) -> Int {
        guard width > 0, maximum > 0 else { return 0 }
        let raw = Double(min(max(x, 0), width) / width) * Double(maximum)
        let snapped = (raw / Double(step)).rounded() * Double(step)
        return min(max(Int(snapped), 0), maximum)
    }

    func position(of value: Int) -> CGFloat {
        guard maximum > 0 else { return 0 }
        return CGFloat(min(max(value, 0), maximum)) / CGFloat(maximum) * width
    }

    static func scale(minimum: Int, target: Int, quantity: Int) -> Int {
        let top = max(minimum, target, quantity)
        let padded = Int((Double(top) * 1.25).rounded(.up))
        let rounded = padded <= 20 ? 20 : ((padded + 9) / 10) * 10
        return max(rounded, 20)
    }
}

struct StockRange: Equatable {
    enum Handle { case minimum, target }

    var minimum: Int
    var target: Int

    func moving(_ handle: Handle, to value: Int) -> StockRange {
        let clamped = max(value, 0)
        switch handle {
        case .minimum:
            let low = min(clamped, max(target, 0))
            let result = StockRange(minimum: low, target: max(target, low))
            return target == 0 ? StockRange(minimum: clamped, target: 0) : result
        case .target:
            return StockRange(minimum: minimum, target: clamped == 0 ? 0 : max(clamped, minimum))
        }
    }

    var isOrdered: Bool { target == 0 || DragModel.inOrder([Double(minimum), Double(target)]) }
}
