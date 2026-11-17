import Design
import Chrome
import SwiftUI

struct Badge: View {
    @Environment(\.appearance) private var appearance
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
        .font(.face(Tokens.TextSize.small, weight: Tokens.Weight.medium))
        .padding(.horizontal, Tokens.Spacing.step8)
        .frame(height: Tokens.Size.chipHeight)
        .foregroundStyle(foreground)
        .background(background, in: Capsule())
        .overlay { if style != .inverse { Capsule().strokeBorder(border, lineWidth: Tokens.Size.hairline) } }
    }

    private var foreground: Color {
        switch style {
        case .quiet: appearance.color(\.inkSecondary)
        case .inverse: appearance.color(\.onInverse)
        case .signal: appearance.color(\.signal)
        }
    }

    private var background: Color {
        switch style {
        case .quiet, .signal: appearance.color(\.well)
        case .inverse: appearance.color(\.inverse)
        }
    }

    private var border: Color { style == .signal ? appearance.color(\.signal).opacity(0.5) : appearance.color(\.line) }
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
    @Environment(\.appearance) private var appearance
    let item: Item
    var size: CGFloat = 40

    var body: some View {
        let image = ImageStore.image(named: item.imageFile)
        ZStack {
            RoundedRectangle(cornerRadius: min(size * 0.25, Tokens.Radius.row), style: .continuous)
                .fill(appearance.color(\.well))
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.08)
            } else {
                Image(systemName: ImageStore.symbolName(item.sfSymbol, category: item.mainCategory))
                    .font(.system(size: size * 0.42, weight: .light))
                    .foregroundStyle(appearance.color(\.mark))
            }
        }
        .frame(width: size, height: size)
    }
}

struct SectionCard<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let title: String
    var symbol: String = ""
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHead(text: Text(verbatim: title))
            VStack(alignment: .leading, spacing: Raster.listInset) {
                content
            }
            .padding(Raster.rowInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(appearance.color(\.well), in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
        }
    }
}

struct InfoRow: View {
    @Environment(\.appearance) private var appearance
    let label: String
    let value: String
    var origin: ValueOrigin? = nil

    var body: some View {
        if !value.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: Raster.gap) {
                Text(label).font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary))
                    .frame(width: CGFloat(Tokens.Size.fieldLabelMinWidth), alignment: .leading)
                Text(value).font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.ink)).textSelection(.enabled)
                Spacer(minLength: 0)
                if let origin {
                    CertaintyDot(level: origin.locallyChanged ? .likely : .sure, label: Text(verbatim: origin.text))
                }
            }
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
            Text(StashText.grouped(value)).font(.face(Tokens.TextSize.body)).monospacedDigit().lineLimit(1)
                .frame(minWidth: 36, alignment: .trailing)
            Stepper("Menge", value: $value, in: range).labelsHidden()
        }
        .fixedSize()
        .layoutPriority(1)
    }
}
