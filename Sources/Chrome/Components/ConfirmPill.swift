import Design
import Shell
import SwiftUI

public enum ConfirmPhase {
    case rest
    case ask
    case running
    case done
}

public struct ConfirmPill<Glyph: View>: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.appLocked) private var locked
    @Environment(\.pillRoom) private var room
    @GestureState private var touching = false
    let label: Text?
    let question: Text
    let yes: Text
    let running: Text?
    let done: Text?
    let undo: Text?
    let holdHint: Text
    let startsAsking: Bool
    let showsProgress: Bool
    let onYes: () -> Void
    let onNo: () -> Void
    let onUndo: () -> Void
    let glyph: Glyph

    @State private var phase: ConfirmPhase?
    @State private var hold: HoldEngine?
    @State private var job: Task<Void, Never>?

    public init(label: Text? = nil, question: Text, yes: Text, running: Text? = nil, done: Text? = nil, undo: Text? = nil,
                holdHint: Text, startsAsking: Bool = false, showsProgress: Bool = true, onYes: @escaping () -> Void,
                onNo: @escaping () -> Void = {}, onUndo: @escaping () -> Void = {}, @ViewBuilder glyph: () -> Glyph) {
        self.label = label
        self.question = question
        self.yes = yes
        self.running = running
        self.done = done
        self.undo = undo
        self.holdHint = holdHint
        self.startsAsking = startsAsking
        self.showsProgress = showsProgress
        self.onYes = onYes
        self.onNo = onNo
        self.onUndo = onUndo
        self.glyph = glyph()
    }

    private var current: ConfirmPhase { phase ?? (startsAsking ? .ask : .rest) }

    public var body: some View {
        if startsAsking {
            pill
        } else {
            restContent
                .padding(CGFloat(Tokens.Spacing.step4))
                .frame(height: CGFloat(Tokens.Size.controlHeight))
                .hidden()
                .overlay(alignment: .trailing) { bounded }
        }
    }

    @ViewBuilder
    private var bounded: some View {
        if let room {
            pill.frame(width: room, alignment: .trailing)
        } else {
            pill.fixedSize()
        }
    }

    private var pill: some View {
        let asking = current == .ask
        let enter = appearance.still ? AnyTransition.identity : AnyTransition.confirmEnter
        return ZStack {
            switch current {
            case .rest: restContent.transition(enter)
            case .ask: askContent.transition(enter)
            case .running: runningContent.transition(enter)
            case .done: doneContent.transition(enter)
            }
        }
        .font(.face(Tokens.TextSize.body))
        .lineHeight(Tokens.LineHeight.control, size: Tokens.TextSize.body)
        .foregroundStyle(appearance.color(\.ink))
        .padding(CGFloat(Tokens.Spacing.step4))
        .frame(height: CGFloat(Tokens.Size.controlHeight))
        .background(Capsule().fill(asking ? appearance.color(\.well) : Color.clear))
        .ring(Capsule(), asking ? appearance.color(\.line) : nil)
        .onDisappear { job?.cancel() }
    }

    private var restContent: some View {
        InnerButton(action: { change(.ask) }) {
            HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                glyph
                if let label { sized(label) }
            }
        }
    }

    private var askContent: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            question
                .lineLimit(1)
                .help(question)
                .layoutPriority(-1)
                .foregroundStyle(appearance.color(\.ink))
            InnerButton(action: decline) { appearance.text("chrome.confirm.no") }
            yesButton
        }
        .padding(.leading, CGFloat(Tokens.Spacing.step8))
    }

    private var yesButton: some View {
        TimelineView(.animation(paused: hold == nil)) { context in
            let fill = hold?.fill(at: context.date) ?? 0
            sized(yes)
                .typeStyle(Tokens.TextStyle.captionEmphasis)
                .foregroundStyle(appearance.color(\.signal))
                .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                .frame(height: CGFloat(Tokens.Size.controlHeightSmall))
                .ring(Capsule(), appearance.color(\.signal))
                .contentShape(Capsule())
                .mask { erase(fill) }
                .blur(radius: CGFloat(fill * Tokens.Confirm.eraseBlur))
                .offset(x: CGFloat(HoldEngine.shake(fill: fill)))
        }
        .help(holdHint)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { confirm() }
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($touching) { _, state, _ in state = true }
                .onChanged { _ in press() }
        )
        .onChange(of: touching) { _, now in if !now { release() } }
        .onChange(of: locked) { _, now in if now { release() } }
        .onHover { inside in if !inside { release() } }
        .focusable()
        .onKeyPress(.return) { confirm(); return .handled }
        .onKeyPress(.space) { confirm(); return .handled }
        .onKeyPress(.escape) { decline(); return .handled }
    }

    private var runningContent: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Spinner(side: Tokens.Size.iconSmall, arc: .quarter, stroke: Tokens.Size.spinnerStroke,
                    duration: Tokens.Duration.spinner, tone: \.ink, track: \.lineStrong)
            if let running { running }
        }
        .typeStyle(Tokens.TextStyle.captionEmphasis)
        .foregroundStyle(appearance.color(\.inkSecondary))
        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
    }

    private var doneContent: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            if let done { done.foregroundStyle(appearance.color(\.ink)) }
            if let undo {
                InnerButton(action: revert) { undo }
            }
        }
        .typeStyle(Tokens.TextStyle.captionEmphasis)
        .padding(.leading, CGFloat(Tokens.Spacing.step8))
        .padding(.trailing, CGFloat(Tokens.Spacing.step4))
    }

    private func sized(_ text: Text) -> some View {
        ZStack {
            if let label { label.hidden() }
            yes.hidden()
            text
        }
        .lineLimit(1)
    }

    private func erase(_ fill: Double) -> LinearGradient {
        let stops = HoldEngine.eraseStops(fill: fill).map {
            Gradient.Stop(color: Color.black.opacity($0.opacity), location: $0.location)
        }
        return LinearGradient(stops: stops, startPoint: .leading, endPoint: .trailing)
    }

    private func change(_ next: ConfirmPhase) {
        withAnimation(appearance.ease(Tokens.Duration.toggle)) { phase = next }
    }

    private func press() {
        guard current == .ask, hold?.forward != true else { return }
        if appearance.still { confirm(); return }
        run(forward: true)
    }

    private func release() {
        guard current == .ask, let hold, hold.forward else { return }
        run(forward: false)
    }

    private func run(forward: Bool) {
        let now = Date()
        let from = hold?.fill(at: now) ?? 0
        let next = HoldEngine(from: from, forward: forward, start: now)
        hold = next
        job?.cancel()
        job = Task { @MainActor in
            try? await Task.sleep(for: .seconds(next.length))
            guard !Task.isCancelled, hold == next else { return }
            if forward { confirm() } else { hold = nil }
        }
    }

    private func confirm() {
        guard current == .ask else { return }
        job?.cancel()
        hold = nil
        onYes()
        guard showsProgress else { change(.rest); return }
        change(.running)
        job = Task { @MainActor in
            try? await Task.sleep(for: .seconds(Tokens.Duration.confirmDoneDelay))
            guard !Task.isCancelled else { return }
            change(.done)
        }
    }

    private func decline() {
        job?.cancel()
        hold = nil
        change(.rest)
        onNo()
    }

    private func revert() {
        change(.rest)
        onUndo()
    }
}

extension ConfirmPill where Glyph == EmptyView {
    public init(label: Text?, question: Text, yes: Text, running: Text? = nil, done: Text? = nil, undo: Text? = nil, holdHint: Text, startsAsking: Bool = false, showsProgress: Bool = true, onYes: @escaping () -> Void, onNo: @escaping () -> Void = {}, onUndo: @escaping () -> Void = {}) {
        self.init(label: label, question: question, yes: yes, running: running, done: done, undo: undo, holdHint: holdHint, startsAsking: startsAsking, showsProgress: showsProgress, onYes: onYes, onNo: onNo, onUndo: onUndo) { EmptyView() }
    }
}

private struct InnerButton<Label: View>: View {
    @Environment(\.appearance) private var appearance
    let action: () -> Void
    @ViewBuilder let label: Label
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            label
                .typeStyle(Tokens.TextStyle.captionEmphasis)
                .foregroundStyle(appearance.color(hovering ? \.ink : \.inkSecondary))
                .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                .frame(height: CGFloat(Tokens.Size.controlHeightSmall))
                .background(Capsule().fill(hovering ? appearance.color(\.hover) : Color.clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

private struct ConfirmEnter: ViewModifier {
    let amount: Double

    func body(content: Content) -> some View {
        content
            .opacity(1 - amount)
            .blur(radius: CGFloat(amount * Tokens.Size.confirmEnterBlur))
    }
}

extension AnyTransition {
    static var confirmEnter: AnyTransition {
        .modifier(active: ConfirmEnter(amount: 1), identity: ConfirmEnter(amount: 0))
    }
}

public enum ConnectionState {
    case connected
    case connecting
    case working
    case notConnected
    case failed
    case unreadable
}

public struct ConnectionStatus: View {
    @Environment(\.appearance) private var appearance
    let state: ConnectionState
    let label: Text
    let inverted: Bool

    public init(state: ConnectionState, label: Text, inverted: Bool = false) {
        self.state = state
        self.label = label
        self.inverted = inverted
    }

    private var ink: InkSet { .of(inverted) }

    private var dotFill: KeyPath<Colors, ColorValue>? {
        switch state {
        case .connected: ink.primary
        case .failed: \.signal
        default: nil
        }
    }

    private var border: KeyPath<Colors, ColorValue> {
        switch state {
        case .connected: ink.primary
        case .connecting, .working, .notConnected: ink.line
        case .failed, .unreadable: \.signal
        }
    }

    private var foreground: KeyPath<Colors, ColorValue> {
        switch state {
        case .connected, .connecting, .working: ink.secondary
        case .notConnected: inverted ? ink.secondary : ink.tertiary
        case .failed, .unreadable: \.signal
        }
    }

    private var spins: Bool { state == .connecting || state == .working }

    public var body: some View {
        let dot = CGFloat(Tokens.Size.statusDot)
        let line = CGFloat(Tokens.Size.hairline)
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            ZStack {
                if let dotFill {
                    Circle().fill(appearance.color(dotFill))
                }
            }
            .frame(width: dot, height: dot)
            .overlay {
                Circle().strokeBorder(appearance.color(border), lineWidth: line)
            }
            .overlay {
                if spins {
                    Spinner(side: Tokens.Size.iconSmall, arc: .status, stroke: Tokens.Size.iconStroke,
                            tone: nil, round: true)
                }
            }
            label
                .lineLimit(1)
                .help(label)
        }
        .font(.face(Tokens.TextSize.small))
        .foregroundStyle(appearance.color(foreground))
        .fixedSize()
    }
}

public enum SpinnerArc: Sendable {
    case thin
    case quarter
    case status

    private static let thinShare = 0.22
    private static let quarterShare = 0.25
    private static let statusShare = 0.3

    var share: Double {
        switch self {
        case .thin: Self.thinShare
        case .quarter: Self.quarterShare
        case .status: Self.statusShare
        }
    }
}

public struct Spinner: View {
    @Environment(\.appearance) private var appearance
    let side: Double
    let arc: SpinnerArc
    let stroke: Double
    let duration: Double
    let tone: KeyPath<Colors, ColorValue>?
    let track: KeyPath<Colors, ColorValue>?
    let round: Bool
    @State private var turn = 0.0

    public init(side: Double = Tokens.Size.symbolSize, arc: SpinnerArc = .thin, stroke: Double = Tokens.Size.hairline,
                duration: Double = Tokens.Duration.thinking, tone: KeyPath<Colors, ColorValue>? = \.ink,
                track: KeyPath<Colors, ColorValue>? = nil, round: Bool = false) {
        self.side = side
        self.arc = arc
        self.stroke = stroke
        self.duration = duration
        self.tone = tone
        self.track = track
        self.round = round
    }

    public var body: some View {
        let line = CGFloat(stroke)
        let style = tone.map { AnyShapeStyle(appearance.color($0)) } ?? AnyShapeStyle(.foreground)
        ZStack {
            if let track {
                Circle().strokeBorder(appearance.color(track), lineWidth: line)
            }
            Circle()
                .inset(by: line / 2)
                .trim(from: 0, to: CGFloat(arc.share))
                .stroke(style, style: StrokeStyle(lineWidth: line, lineCap: round ? .round : .butt))
        }
        .frame(width: CGFloat(side), height: CGFloat(side))
        .rotationEffect(.radians(turn))
        .task {
            guard !appearance.still else { return }
            withAnimation(.linear(duration: duration).repeatForever(autoreverses: false)) { turn = 2 * .pi }
        }
    }
}

private struct RowPill: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(minWidth: CGFloat(Tokens.Size.confirmPillWidth), alignment: .trailing)
            .padding(.trailing, -CGFloat(Tokens.Size.confirmPillOffset))
    }
}

extension View {
    public func rowPill() -> some View {
        modifier(RowPill())
    }
}
