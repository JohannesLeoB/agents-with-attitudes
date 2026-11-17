import Core
import Design
import SwiftUI

public struct StreamReveal: TextRenderer {
    let fades: [Double]
    let caret: Color?

    public init(fades: [Double], caret: Color?) {
        self.fades = fades
        self.caret = caret
    }

    public var displayPadding: EdgeInsets {
        let room = CGFloat(Tokens.Size.wordInBlur + Tokens.Size.wordInLift)
        return EdgeInsets(top: room, leading: room, bottom: room, trailing: room + CGFloat(Tokens.Spacing.step4))
    }

    public func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let total = layout.reduce(0) { sum, line in line.reduce(sum) { $0 + $1.count } }
        var index = 0
        var end: CGRect?
        for line in layout {
            for run in line {
                defer { end = run.typographicBounds.rect }
                guard total - index - run.count < fades.count else {
                    context.draw(run)
                    index += run.count
                    continue
                }
                for slice in run {
                    let back = total - index - 1
                    index += 1
                    guard back < fades.count, fades[back] < 1 else {
                        context.draw(slice)
                        continue
                    }
                    let shown = fades[back]
                    var copy = context
                    copy.opacity = shown
                    copy.translateBy(x: 0, y: CGFloat(Tokens.Size.wordInLift * (1 - shown)))
                    copy.addFilter(.blur(radius: CGFloat(Tokens.Size.wordInBlur * (1 - shown))))
                    copy.draw(slice)
                }
            }
        }
        guard let caret, let end else { return }
        let width = CGFloat(Tokens.Size.handleThicknessActive)
        let bar = CGRect(x: end.maxX + width, y: end.minY, width: width, height: end.height)
        context.fill(Path(roundedRect: bar, cornerRadius: CGFloat(Tokens.Radius.stroke)), with: .color(caret))
    }
}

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

    public var body: some View {
        let prose = ProseEngine.read(text)
        let length = text.count
        TimelineView(.animation(paused: appearance.still)) { context in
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
