import Design
import Shell
import SwiftUI

public struct StepTimeline: View {
    public enum State: Equatable, Sendable {
        case done
        case running
        case failed
    }

    public struct Step: Identifiable, Equatable {
        public let id: Int
        public let name: String
        public let detail: String?
        public let state: State
        public let time: String?

        public init(id: Int, name: String, detail: String?, state: State, time: String?) {
            self.id = id
            self.name = name
            self.detail = detail
            self.state = state
            self.time = time
        }
    }

    @Environment(\.appearance) private var appearance
    let steps: [Step]
    let summary: String
    let showHelp: String
    let hideHelp: String
    let ink: InkSet
    let field: KeyPath<Colors, ColorValue>
    let hot: KeyPath<Colors, ColorValue>
    @SwiftUI.State private var open = false

    public init(steps: [Step], summary: String, showHelp: String, hideHelp: String, ink: InkSet = .lane,
                field: KeyPath<Colors, ColorValue> = \.well, hot: KeyPath<Colors, ColorValue> = \.hover) {
        self.steps = steps
        self.summary = summary
        self.showHelp = showHelp
        self.hideHelp = hideHelp
        self.ink = ink
        self.field = field
        self.hot = hot
    }

    private var current: Step? { steps.last { $0.state == .running } }

    private var failed: Bool { steps.contains { $0.state == .failed } }

    public var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
            if let current {
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    Spinner(side: SheetValues.smallIcon, stroke: Tokens.Size.spinnerStroke, duration: Tokens.Duration.spinner, tone: ink.primary)
                    TextShimmer(text: Text(verbatim: current.detail.map { appearance.format("shell.join.pair", current.name, $0) } ?? current.name), ink: ink)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(height: CGFloat(Tokens.Size.stepRow))
            } else {
                Disclosure(open: open, help: open ? hideHelp : showHelp) {
                    HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                        Glyph.small(failed ? .alert : .tick)
                            .foregroundStyle(appearance.color(failed ? \.signal : ink.tertiary))
                        Text(verbatim: summary)
                            .foregroundStyle(appearance.color(ink.tertiary))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                } action: {
                    open.toggle()
                }
            }
            if open || current != nil {
                rail
                    .transition(.opacity)
            }
        }
        .font(.face(Tokens.TextSize.small))
        .animation(appearance.ease(Tokens.Duration.chevron), value: open)
        .animation(appearance.ease(Tokens.Duration.toggle), value: steps)
    }

    private var rail: some View {
        let column = CGFloat(Tokens.Spacing.step12)
        return VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step2)) {
            ForEach(steps) { step in
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    dot(step.state)
                        .frame(width: column)
                    row(step)
                }
                .frame(minHeight: CGFloat(Tokens.Size.stepRow))
            }
        }
        .background(alignment: .leading) {
            Rectangle()
                .fill(appearance.color(ink.line))
                .frame(width: CGFloat(Tokens.Size.hairline))
                .padding(.vertical, CGFloat(Tokens.Size.stepRow) / 2)
                .padding(.leading, (column - CGFloat(Tokens.Size.hairline)) / 2)
        }
    }

    private func dot(_ state: State) -> some View {
        let side = CGFloat(Tokens.Size.stepDot)
        let tone: KeyPath<Colors, ColorValue> = switch state {
        case .done: ink.tertiary
        case .running: ink.primary
        case .failed: \.signal
        }
        return Circle()
            .fill(appearance.color(tone))
            .frame(width: side, height: side)
            .background {
                if state == .running {
                    Circle()
                        .fill(appearance.color(hot))
                        .padding(-CGFloat(Tokens.Size.stepDotHalo))
                }
            }
            .accessibilityHidden(true)
    }

    private func row(_ step: Step) -> some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Group {
                if step.state == .running {
                    TextShimmer(text: Text(verbatim: step.name), ink: ink)
                } else {
                    Text(verbatim: step.name)
                        .foregroundStyle(appearance.color(step.state == .failed ? \.signal : ink.primary))
                }
            }
            .font(.face(Tokens.TextSize.small, weight: Tokens.Weight.medium))
            .lineLimit(1)
            .fixedSize()
            if let detail = step.detail {
                Text(verbatim: detail)
                    .font(.system(size: CGFloat(Tokens.TextSize.small), design: .monospaced))
                    .foregroundStyle(appearance.color(ink.secondary))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step6))
                    .frame(height: CGFloat(Tokens.Size.stepDetail))
                    .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.field)).fill(appearance.color(field)))
                    .help(Text(verbatim: detail))
            }
            Spacer(minLength: 0)
            trailing(step)
        }
    }

    @ViewBuilder
    private func trailing(_ step: Step) -> some View {
        switch step.state {
        case .running:
            Spinner(side: SheetValues.smallIcon, stroke: Tokens.Size.spinnerStroke, duration: Tokens.Duration.spinner, tone: ink.primary)
        case .failed:
            Glyph.small(.alert)
                .foregroundStyle(appearance.color(\.signal))
        case .done:
            if let time = step.time {
                Text(verbatim: time)
                    .foregroundStyle(appearance.color(ink.tertiary))
                    .monospacedDigit()
                    .fixedSize()
            }
        }
    }
}
