import SwiftUI

struct Badge: View {
    enum Style { case quiet, inverse, signal }

    let text: String
    var style: Style = .quiet
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol).font(.system(size: 10)) }
            Text(text).lineLimit(1)
        }
        .fixedSize()
        .font(.alfaSmallMedium)
        .padding(.horizontal, Tok.Space.step8)
        .frame(height: Tok.Size.chipHeight)
        .foregroundStyle(foreground)
        .background(background, in: Capsule())
        .overlay { if style != .inverse { Capsule().strokeBorder(border, lineWidth: Tok.Size.hairline) } }
    }

    private var foreground: Color {
        switch style {
        case .quiet: Tok.C.ink2
        case .inverse: Tok.C.onInv
        case .signal: Tok.C.signal
        }
    }

    private var background: Color {
        switch style {
        case .quiet, .signal: Tok.C.well
        case .inverse: Tok.C.inv
        }
    }

    private var border: Color { style == .signal ? Tok.C.signal.opacity(0.5) : Tok.C.line }
}

struct VoltageBadge: View {
    let volts: Double?
    var body: some View {
        if let volts {
            Badge(text: "\(NumberText.format(volts)) V", style: .inverse, symbol: "bolt.fill")
        }
    }
}

struct ItemThumbnail: View {
    let item: Item
    var size: CGFloat = 40

    var body: some View {
        let image = ImageStore.image(named: item.imageFile)
        ZStack {
            RoundedRectangle(cornerRadius: min(size * 0.25, Tok.Radius.row), style: .continuous)
                .fill(Tok.C.well)
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.08)
            } else {
                Image(systemName: ImageStore.symbolName(item.sfSymbol, category: item.mainCategory))
                    .font(.system(size: size * 0.42, weight: .light))
                    .foregroundStyle(Tok.C.mark)
            }
        }
        .frame(width: size, height: size)
    }
}

struct SectionCard<Content: View>: View {
    let title: String
    var symbol: String = ""
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step8) {
            HStack(spacing: 6) {
                if !symbol.isEmpty { Image(systemName: symbol).font(.system(size: 11)) }
                Text(title.uppercased()).tracking(0.6)
            }
            .font(.alfaSmallMedium)
            .foregroundStyle(Tok.C.ink3)
            .padding(.leading, Tok.Space.step4)

            VStack(alignment: .leading, spacing: Tok.Space.step8) {
                content
            }
            .padding(Tok.Space.step12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tok.C.well, in: RoundedRectangle(cornerRadius: Tok.Radius.row + 4, style: .continuous))
        }
    }
}

struct InfoRow: View {
    let label: String
    let value: String
    var origin: ValueOrigin? = nil

    var body: some View {
        if !value.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: Tok.Space.step8) {
                Text(label).font(.alfaSmall).foregroundStyle(Tok.C.ink3).frame(width: 118, alignment: .leading)
                Text(value).font(.alfaBody).foregroundStyle(Tok.C.ink).textSelection(.enabled)
                Spacer(minLength: 0)
                if let origin {
                    Circle()
                        .strokeBorder(Tok.C.ink3, lineWidth: 1)
                        .background(Circle().fill(origin.locallyChanged ? Color.clear : Tok.C.ink3))
                        .frame(width: 6, height: 6)
                        .help(origin.text)
                        .accessibilityLabel(origin.text)
                }
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            usedWidth = max(usedWidth, x - spacing)
        }
        return CGSize(width: usedWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

struct OptionalNumberField: View {
    let title: String
    var unit: String = ""
    @Binding var value: Double?
    @State private var text = ""

    var body: some View {
        HStack {
            TextField(title, text: $text)
                .onChange(of: text) { _, newValue in value = NumberText.parse(newValue) }
            if !unit.isEmpty { Text(unit).foregroundStyle(.secondary) }
        }
        .onAppear { text = NumberText.format(value) }
    }
}


struct QuantityStepper: View {
    @Binding var value: Int
    var range: ClosedRange<Int> = 1...1_000_000_000

    var body: some View {
        HStack(spacing: 4) {
            Text(StashText.grouped(value)).font(.alfaBody).monospacedDigit().lineLimit(1)
                .frame(minWidth: 36, alignment: .trailing)
            Stepper("Menge", value: $value, in: range).labelsHidden()
        }
        .fixedSize()
        .layoutPriority(1)
    }
}
