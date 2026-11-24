import Design
import Foundation

public enum CommandBarEngine {
    public static func plan<Action>(main start: [CommandSlot<Action>], tail: [CommandSlot<Action>], fan: [CommandSlot<Action>],
                                    fold: [CommandSlot<Action>], staticMore: Bool, width: Double) -> CommandPlan<Action> {
        let gap = Tokens.Size.headGap
        func sum(_ slots: [CommandSlot<Action>]) -> Double {
            slots.reduce(0) { $0 + $1.cost } + Double(max(0, slots.count - 1)) * gap
        }
        func end(_ hidden: [CommandSlot<Action>]) -> [CommandSlot<Action>] {
            let more = !hidden.isEmpty || staticMore
            var result = tail
            if more { result.append(.more) }
            if !result.isEmpty, !fan.isEmpty || !fold.isEmpty { result.append(.separator) }
            return result + fan + fold
        }
        var main = start
        var hidden: [CommandSlot<Action>] = []
        var tailEnd = end([])
        func fits() -> Bool {
            sum(main) + (main.isEmpty ? 0 : gap) + sum(tailEnd) + Tokens.Size.commandSlack <= width
        }
        while !fits(), main.contains(where: { $0.kind == .button }) {
            guard let candidate = main.filter({ $0.kind == .button }).max(by: { $0.priority < $1.priority }) else { break }
            hidden.append(candidate)
            main.removeAll { $0 == candidate }
            main = main.enumerated().filter { index, slot in
                !(slot.kind == .separator && (index == 0 || index == main.count - 1 || main[index - 1].kind == .separator))
            }.map(\.element)
            tailEnd = end(hidden.filter { !$0.off })
        }
        return CommandPlan(main: main, end: tailEnd, overflow: hidden.sorted { $0.priority < $1.priority }.filter { !$0.off })
    }

    public static func foot<Action>(start: [CommandSlot<Action>], end: [CommandSlot<Action>], width: Double) -> CommandPlan<Action> {
        let kept = end.filter { $0.kind != .more }
        let room = kept.reduce(0) { $0 + $1.cost } + Double(kept.count) * Tokens.Size.headGap
        let base = plan(main: start, tail: [], fan: [], fold: [], staticMore: kept.count < end.count, width: width - room)
        return CommandPlan(main: base.main, end: base.end + kept, overflow: base.overflow)
    }
}
