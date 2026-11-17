import Design
import SwiftUI

public struct InputField<Trailing: View>: View {
    @Environment(\.appearance) private var appearance
    @Binding var text: String
    let placeholder: Text?
    let labelKey: String
    let secret: Bool
    let focus: FocusState<Bool>.Binding?
    let trailing: Trailing

    public init(text: Binding<String>, placeholder: Text?, labelKey: String, secret: Bool = false,
                focus: FocusState<Bool>.Binding? = nil, @ViewBuilder trailing: () -> Trailing) {
        self._text = text
        self.placeholder = placeholder
        self.labelKey = labelKey
        self.secret = secret
        self.focus = focus
        self.trailing = trailing()
    }

    public var body: some View {
        FieldLayout {
            field
            trailing
        }
        .frame(height: CGFloat(Tokens.Spacing.step28))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(appearance.color(\.ink))
                .frame(height: CGFloat(Tokens.Size.hairline))
        }
    }

    @ViewBuilder
    private var field: some View {
        let base = Group {
            if secret {
                SecureField(text: $text, prompt: placeholder) { appearance.text(labelKey) }
            } else {
                TextField(text: $text, prompt: placeholder) { appearance.text(labelKey) }
            }
        }
        .textFieldStyle(.plain)
        .font(.face(Tokens.TextSize.body))
        .foregroundStyle(appearance.color(\.ink))
        .autocorrectionDisabled()
        .accessibilityLabel(appearance.text(labelKey))
        if let focus {
            base.focused(focus)
        } else {
            base
        }
    }
}

private struct FieldLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        return CGSize(width: proposal.width ?? subviews.reduce(0) { $0 + $1.sizeThatFits(.unspecified).width }, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let field = subviews.first else { return }
        let gap = CGFloat(Tokens.Spacing.step8)
        var width: CGFloat = 0
        if subviews.count > 1 {
            let trailing = subviews[1]
            width = min(trailing.sizeThatFits(.unspecified).width, bounds.width * SheetValues.fieldTrailingMaxShare)
            if width > 0 {
                trailing.place(at: CGPoint(x: bounds.maxX - width, y: bounds.midY), anchor: .leading,
                               proposal: ProposedViewSize(width: width, height: bounds.height))
            }
        }
        let rest = bounds.width - (width > 0 ? width + gap : 0)
        field.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(width: rest, height: bounds.height))
    }
}

extension InputField where Trailing == EmptyView {
    public init(text: Binding<String>, placeholder: Text?, labelKey: String, secret: Bool = false, focus: FocusState<Bool>.Binding? = nil) {
        self.init(text: text, placeholder: placeholder, labelKey: labelKey, secret: secret, focus: focus) { EmptyView() }
    }
}

public struct ToggleSwitch: View {
    @Environment(\.appearance) private var appearance
    @Binding var isOn: Bool
    let labelKey: String

    public init(isOn: Binding<Bool>, labelKey: String) {
        self._isOn = isOn
        self.labelKey = labelKey
    }

    public var body: some View {
        let height = Tokens.Spacing.step20
        let knob = Tokens.Spacing.step16
        Button(action: { isOn.toggle() }) {
            ZStack(alignment: .topLeading) {
                Capsule().fill(isOn ? appearance.color(\.ink) : Color.clear)
                Circle()
                    .fill(appearance.color(isOn ? \.lane : \.inkTertiary))
                    .frame(width: CGFloat(knob), height: CGFloat(knob))
                    .offset(
                        x: CGFloat(isOn ? Tokens.Size.toggleKnobOffsetOn : Tokens.Size.toggleKnobOffsetOff),
                        y: CGFloat(Tokens.Spacing.step2)
                    )
            }
            .frame(width: CGFloat(Tokens.Spacing.step32), height: CGFloat(height))
            .ring(Pill(), isOn ? nil : appearance.color(\.lineStrong))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(appearance.text(labelKey))
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .animation(appearance.ease(Tokens.Duration.toggle), value: isOn)
    }
}

public struct SegmentOption<ID: Hashable>: Identifiable {
    public let id: ID
    public let label: Text

    public init(id: ID, label: Text) {
        self.id = id
        self.label = label
    }
}

public struct SegmentedControl<ID: Hashable>: View {
    @Environment(\.appearance) private var appearance
    let options: [SegmentOption<ID>]
    @Binding var selection: ID

    public init(options: [SegmentOption<ID>], selection: Binding<ID>) {
        self.options = options
        self._selection = selection
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(options) { option in
                let on = option.id == selection
                Button(action: { selection = option.id }) {
                    option.label
                        .lineLimit(1)
                        .typeStyle(Tokens.TextStyle.control)
                        .foregroundStyle(appearance.color(on ? \.onInverse : \.inkSecondary))
                        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                        .frame(height: CGFloat(Tokens.Spacing.step24))
                        .background(Capsule().fill(on ? appearance.color(\.inverse) : Color.clear))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(CGFloat(Tokens.Spacing.step2))
        .ring(Pill(), appearance.color(\.lineStrong))
    }
}

public enum TextFit: Sendable {
    case wrap
    case whole
    case middle
}

public struct FieldRow<Trailing: View>: View {
    @Environment(\.appearance) private var appearance
    let label: Text
    let sub: Text?
    let line: Bool
    let labelWidth: Double?
    let labelGap: Double
    let labelFit: TextFit
    let subFit: TextFit
    let trailing: Trailing
    @State private var width: CGFloat?

    public init(label: Text, sub: Text? = nil, line: Bool = true, labelWidth: Double? = nil, labelGap: Double = Tokens.Spacing.step8,
                labelFit: TextFit = .wrap, subFit: TextFit = .wrap, @ViewBuilder trailing: () -> Trailing) {
        self.label = label
        self.sub = sub
        self.line = line
        self.labelWidth = labelWidth
        self.labelGap = labelGap
        self.labelFit = labelFit
        self.subFit = subFit
        self.trailing = trailing()
    }

    private var room: CGFloat? {
        width.map { max(0, $0 - 2 * Raster.markEdge + CGFloat(Tokens.Size.confirmPillOffset)) }
    }

    public var body: some View {
        Group {
            if let labelWidth {
                HStack(spacing: CGFloat(labelGap)) {
                    label.designText(\.inkTertiary, size: Tokens.TextSize.small).frame(width: CGFloat(labelWidth), alignment: .leading)
                    trailing
                }
            } else {
                FieldRowLayout(gap: CGFloat(Tokens.Spacing.step12), rise: CGFloat(Tokens.Spacing.step4), minimum: CGFloat(Tokens.Size.fieldLabelMinWidth)) {
                    VStack(alignment: .leading, spacing: 0) {
                        label
                            .lineLimit(labelFit == .wrap ? 2 : 1)
                            .truncationMode(labelFit == .middle ? .middle : .tail)
                            .fixedSize(horizontal: labelFit == .whole, vertical: true)
                            .help(label)
                            .typeStyle(Tokens.TextStyle.body)
                            .foregroundStyle(appearance.color(\.ink))
                        if let sub {
                            sub
                                .lineLimit(subFit == .middle ? 2 : nil)
                                .truncationMode(subFit == .middle ? .middle : .tail)
                                .help(subFit == .middle ? sub : Text(verbatim: ""))
                                .typeStyle(Tokens.TextStyle.caption)
                                .monospacedDigit()
                                .foregroundStyle(appearance.color(\.inkTertiary))
                                .lineHeight(Tokens.TextStyle.caption.lineHeight, size: Tokens.TextStyle.caption.size)
                                .fixedSize(horizontal: subFit == .whole, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: CGFloat(Tokens.Spacing.step12)) { trailing }
                        .environment(\.pillRoom, room)
                }
                .padding(.vertical, Raster.contentTop)
            }
        }
        .padding(.horizontal, Raster.markEdge)
        .frame(minHeight: Raster.head)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .overlay(alignment: .bottom) {
            if line {
                Hairline().padding(.horizontal, Raster.markEdge)
            }
        }
    }
}

struct FieldRowLayout: Layout {
    let gap: CGFloat
    let rise: CGFloat
    let minimum: CGFloat

    private struct Plan {
        let trailing: CGFloat
        let label: CGFloat
        let stacked: Bool
    }

    private func plan(_ width: CGFloat, _ subviews: Subviews) -> Plan {
        let label = subviews[0].sizeThatFits(.unspecified).width
        let ideal = subviews[1].sizeThatFits(.unspecified).width
        let least = subviews[1].sizeThatFits(ProposedViewSize(width: 0, height: nil)).width
        if label == 0 {
            return Plan(trailing: min(ideal, width), label: 0, stacked: false)
        }
        let room = max(0, width - gap)
        if label + ideal <= room {
            return Plan(trailing: ideal, label: room - ideal, stacked: false)
        }
        if least > room - min(label, minimum) {
            return Plan(trailing: min(ideal, width), label: width, stacked: true)
        }
        let floor = min(label, max(minimum, room * (1 - CGFloat(Tokens.Ratio.fieldValueMax))))
        let trailing = min(ideal, max(least, room - floor))
        return Plan(trailing: trailing, label: room - trailing, stacked: false)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let width = proposal.width ?? (subviews[0].sizeThatFits(.unspecified).width + gap + subviews[1].sizeThatFits(.unspecified).width)
        let plan = plan(width, subviews)
        let label = subviews[0].sizeThatFits(ProposedViewSize(width: plan.label, height: nil))
        let trailing = subviews[1].sizeThatFits(ProposedViewSize(width: plan.trailing, height: nil))
        let height = plan.stacked ? label.height + rise + trailing.height : max(label.height, trailing.height)
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let plan = plan(bounds.width, subviews)
        let label = subviews[0].sizeThatFits(ProposedViewSize(width: plan.label, height: nil))
        let trailing = subviews[1].sizeThatFits(ProposedViewSize(width: plan.trailing, height: nil))
        if plan.stacked {
            subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading,
                              proposal: ProposedViewSize(width: plan.label, height: label.height))
            subviews[1].place(at: CGPoint(x: max(bounds.minX, bounds.maxX - trailing.width), y: bounds.maxY), anchor: .bottomLeading,
                              proposal: ProposedViewSize(width: plan.trailing, height: trailing.height))
            return
        }
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                          proposal: ProposedViewSize(width: plan.label, height: label.height))
        subviews[1].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing,
                          proposal: ProposedViewSize(width: plan.trailing, height: trailing.height))
    }
}

public struct ValueField: View {
    @Environment(\.appearance) private var appearance
    @Binding var text: String
    let labelKey: String
    let prompt: Text?
    let fit: TextFit
    let onEnd: (() -> Void)?
    @FocusState private var focused: Bool

    public init(text: Binding<String>, labelKey: String, prompt: Text? = nil, fit: TextFit = .wrap, onEnd: (() -> Void)? = nil) {
        self._text = text
        self.labelKey = labelKey
        self.prompt = prompt
        self.fit = fit
        self.onEnd = onEnd
    }

    public var body: some View {
        Group {
            if fit == .wrap {
                field(.vertical).lineLimit(1...2)
            } else {
                line
            }
        }
        .frame(minHeight: CGFloat(Tokens.Spacing.step28))
    }

    private var resting: Bool { !focused && !text.isEmpty }

    private var line: some View {
        ZStack(alignment: .trailing) {
            if fit == .whole {
                shown.hidden()
            }
            field(.horizontal).opacity(resting ? 0 : 1)
            if resting {
                shown
                    .truncationMode(.middle)
                    .help(text)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .contentShape(Rectangle())
                    .onTapGesture { focused = true }
            }
        }
        .fixedSize(horizontal: fit == .whole, vertical: false)
    }

    private var shown: some View {
        Text(verbatim: text)
            .lineLimit(1)
            .font(.face(Tokens.TextSize.body))
            .foregroundStyle(appearance.color(\.ink))
    }

    private func field(_ axis: Axis) -> some View {
        TextField(text: $text, prompt: prompt?.foregroundStyle(appearance.color(\.inkTertiary)), axis: axis) { appearance.text(labelKey) }
            .textFieldStyle(.plain)
            .focused($focused)
            .onSubmit { onEnd?() }
            .onChange(of: focused) { _, now in if !now { onEnd?() } }
            .multilineTextAlignment(.trailing)
            .font(.face(Tokens.TextSize.body))
            .foregroundStyle(appearance.color(\.ink))
            .autocorrectionDisabled()
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
}
