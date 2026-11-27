import Design
import SwiftUI

public struct BoardColumn<Item: Identifiable>: Identifiable {
    public let id: String
    let title: Text
    let items: [Item]

    public init(id: String, title: Text, items: [Item]) {
        self.id = id
        self.title = title
        self.items = items
    }
}

public struct ColumnBoard<Item: Identifiable, Payload: Transferable & Sendable, Card: View>: View {
    let columns: [BoardColumn<Item>]
    let axes: Axis.Set
    let inset: Double
    let payload: (Item) -> Payload
    let drop: @MainActor @Sendable (Payload, String) -> Void
    let card: (Item) -> Card

    public init(columns: [BoardColumn<Item>], axes: Axis.Set = [.horizontal, .vertical], inset: Double = Raster.listInset,
                payload: @escaping (Item) -> Payload,
                drop: @escaping @MainActor @Sendable (Payload, String) -> Void, @ViewBuilder card: @escaping (Item) -> Card) {
        self.columns = columns
        self.axes = axes
        self.inset = inset
        self.payload = payload
        self.drop = drop
        self.card = card
    }

    public var body: some View {
        if axes.contains(.vertical) {
            GeometryReader { proxy in
                board(height: Double(proxy.size.height) - inset)
            }
        } else {
            board(height: Tokens.Size.listMinHeight)
        }
    }

    private func board(height: Double) -> some View {
        ScrollView(axes) {
            HStack(alignment: .top, spacing: CGFloat(Tokens.Spacing.step8)) {
                ForEach(columns) { column in
                    BoardLane(column: column, height: max(height, Tokens.Size.listMinHeight), payload: payload, drop: drop, card: card)
                }
            }
            .padding(.horizontal, CGFloat(inset))
            .padding(.bottom, CGFloat(inset))
        }
        .scrollIndicators(.automatic)
    }
}

private struct BoardLane<Item: Identifiable, Payload: Transferable & Sendable, Card: View>: View {
    @Environment(\.appearance) private var appearance
    let column: BoardColumn<Item>
    let height: Double
    let payload: (Item) -> Payload
    let drop: @MainActor @Sendable (Payload, String) -> Void
    let card: (Item) -> Card

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        let id = column.id
        let drop = drop
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                column.title
                    .designText(\.ink, Tokens.TextStyle.bodyEmphasis)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(verbatim: String(column.items.count))
                    .designText(\.inkTertiary, Tokens.TextStyle.caption)
                    .monospacedDigit()
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
            LazyVStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
                ForEach(column.items) { item in
                    card(item).draggable(payload(item))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(CGFloat(Tokens.Spacing.step8))
        .frame(width: CGFloat(Tokens.Size.boardColumn), alignment: .topLeading)
        .frame(minHeight: CGFloat(height), alignment: .top)
        .background(shape.fill(appearance.color(\.well)))
        .contentShape(shape)
        .dropSpot(Payload.self) { payload, _ in drop(payload, id) }
    }
}

public struct BoardCard: View {
    @Environment(\.appearance) private var appearance
    let title: Text
    let meta: Text?
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    public init(title: Text, meta: Text? = nil, selected: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.meta = meta
        self.selected = selected
        self.action = action
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
            title
                .designText(\.ink, Tokens.TextStyle.bodyEmphasis)
                .lineLimit(2)
            if let meta {
                meta
                    .designText(\.inkSecondary, Tokens.TextStyle.caption)
                    .lineLimit(1)
            }
        }
        .padding(CGFloat(Tokens.Spacing.step12))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(appearance.color(hovering ? \.hover : \.lane)))
        .ring(shape, selected ? appearance.color(\.inkTertiary) : appearance.color(\.line))
        .contentShape(shape)
        .onHover { hovering = $0 }
        .onTapGesture(perform: action)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, action)
    }
}
