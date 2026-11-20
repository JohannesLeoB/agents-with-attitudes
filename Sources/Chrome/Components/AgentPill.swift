import Design
import SwiftUI

public struct AgentPill: View {
    @Environment(\.appearance) private var appearance
    let label: Text
    let paused: Bool
    @State private var start = Date()

    public init(label: Text, paused: Bool = false) {
        self.label = label
        self.paused = paused
    }

    private var still: Bool { appearance.still || paused }

    public var body: some View {
        TimelineView(.animation(paused: still)) { context in
            pill(elapsed: still ? 0 : context.date.timeIntervalSince(start))
        }
        .frame(width: CGFloat(Tokens.Size.agentPillWidth), height: CGFloat(Tokens.Size.agentPillHeight))
        .clipShape(Capsule())
        .accessibilityElement()
        .accessibilityLabel(label)
        .help(label)
    }

    private func pill(elapsed: Double) -> some View {
        let dot = CGFloat(Tokens.Size.agentPillDot)
        let count = Tokens.Count.agentPillDots
        let width = CGFloat(Tokens.Size.agentPillWidth)
        let step = (width - dot * 2) / CGFloat(count - 1)
        let colors = [appearance.mood(\.coral), appearance.mood(\.apricot), appearance.mood(\.rose)]
        return ZStack(alignment: .leading) {
            appearance.color(\.orb)
            ForEach(0..<count, id: \.self) { index in
                let swing = Self.swing(elapsed: elapsed, index: index, count: count)
                Circle()
                    .fill(colors[index])
                    .frame(width: dot, height: dot)
                    .scaleEffect(1 + (Tokens.Ratio.agentPillSwell - 1) * swing)
                    .offset(x: dot / 2 + step * CGFloat(index) + dot * CGFloat(Tokens.Ratio.agentPillTravel * (swing * 2 - 1)),
                            y: dot * CGFloat(Tokens.Ratio.agentPillTravel * (1 - swing * 2)) / 2)
            }
            .blur(radius: CGFloat(Tokens.Size.agentPillBlur))
        }
        .compositingGroup()
    }

    static func swing(elapsed: Double, index: Int, count: Int) -> Double {
        let turn = elapsed / Tokens.Duration.agentPillLoop + Double(index) / Double(count)
        return (1 - cos(turn * .pi * 2)) / 2
    }
}
