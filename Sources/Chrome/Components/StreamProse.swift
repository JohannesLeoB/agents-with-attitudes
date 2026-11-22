import Core
import Design
import SwiftUI

public struct StreamProse: View {
    private struct Arrival {
        let end: Int
        let at: Date
    }

    @Environment(\.appearance) private var appearance
    let text: String
    let ink: InkSet
    let field: KeyPath<Colors, ColorValue>
    @State private var arrivals: [Arrival] = []
    @State private var start = Date()

    public init(text: String, ink: InkSet = .lane, field: KeyPath<Colors, ColorValue> = \.well) {
        self.text = text
        self.ink = ink
        self.field = field
    }

    @Environment(\.controlActiveState) private var activity

    public var body: some View {
        let prose = ProseEngine.read(text)
        let length = text.count
        TimelineView(.animation(paused: appearance.still || activity == .inactive)) { context in
            ProseColumn(prose: prose, ink: ink, field: field, reveal: reveal(at: context.date, length: length))
        }
        .onChange(of: length, initial: true) { _, next in
            let now = Date()
            guard !arrivals.isEmpty else {
                arrivals = [Arrival(end: next, at: .distantPast)]
                return
            }
            let settled = arrivals.last { now.timeIntervalSince($0.at) >= Tokens.Duration.rowSequence }
            let fresh = arrivals.filter { now.timeIntervalSince($0.at) < Tokens.Duration.rowSequence }
            arrivals = (settled.map { [$0] } ?? []) + fresh + [Arrival(end: next, at: now)]
        }
    }

    private func reveal(at now: Date, length: Int) -> StreamReveal {
        let on = appearance.still
            || (now.timeIntervalSince(start) / Tokens.Duration.blink).truncatingRemainder(dividingBy: 1) < Tokens.Ratio.caretOn
        let caret = on ? appearance.color(ink.tertiary) : nil
        guard !appearance.still else { return StreamReveal(fades: [], caret: caret) }
        var fades: [Double] = []
        for index in arrivals.indices.reversed() {
            let arrival = arrivals[index]
            let shown = min(1, max(0, now.timeIntervalSince(arrival.at) / Tokens.Duration.rowSequence))
            guard shown < 1 else { break }
            let earlier = index > arrivals.startIndex ? arrivals[index - 1].end : 0
            fades += Array(repeating: shown, count: max(0, min(arrival.end, length) - earlier))
        }
        return StreamReveal(fades: fades, caret: caret)
    }
}
