import Chrome
import Design
import SwiftData
import SwiftUI

struct ItemTilesView: View {
    let items: [Item]
    let allItems: [Item]
    @Environment(AppState.self) private var app
    @Environment(\.appearance) private var appearance
    @Environment(\.modelContext) private var context
    @Query(sort: \Basket.created) private var baskets: [Basket]
    @Query private var basketLines: [BasketLine]
    @Query(sort: \Project.created) private var projects: [Project]
    @Query private var projectLines: [ProjectLine]

    nonisolated private static let space = "tiles"

    private var displayed: [Item] {
        guard let lifted = app.stage.lifted, let slot = app.stage.choice.slot else { return items }
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        return DragModel.moving(lifted, in: items.map(\.position), to: slot).compactMap { byPosition[$0] }
    }

    var body: some View {
        let shown = displayed
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Tok.Size.overviewTileMinWidthSmall - 40), spacing: Tok.Space.step12)],
                      spacing: Tok.Space.step12) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, item in
                    ItemTile(item: item, selected: app.selectedPosition == item.position)
                        .opacity(app.stage.opacity(of: item.position))
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { app.stage.slots[index] = $0 }
                        .onTapGesture {
                            app.select(item.position)
                            app.reveal(false)
                        }
                        .simultaneousGesture(TapGesture(count: 2).onEnded { app.reveal(true) })
                        .gesture(drag(item, at: index))
                        .onDisappear { app.stage.lost(item.position) }
                        .accessibilityAddTraits(.isButton)
                }
            }
            .padding(Tok.Space.step12)
            .coordinateSpace(.named(Self.space))
            .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { app.stage.gridOrigin = $0 }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { app.stage.gridBounds = $0 }
        .eventMonitor(.keyDown, active: app.stage.phase == .floating) { sample in
            guard sample.event.charactersIgnoringModifiers == "\u{1b}" else { return false }
            app.stage.cancel()
            return true
        }
        .onChange(of: items.count) { _, count in app.stage.slots = app.stage.slots.filter { $0.key < count } }
        .onDisappear {
            app.stage.end()
            app.stage.gridBounds = .null
        }
    }

    private func drag(_ item: Item, at index: Int) -> some Gesture {
        DragGesture(minimumDistance: CGFloat(Tokens.Size.dragStart), coordinateSpace: .global)
            .onChanged { value in
                let stage = app.stage
                if stage.phase == .idle {
                    stage.still = appearance.still
                    guard stage.lift(item, at: index, pointer: value.startLocation) else { return }
                    app.trace("item.lift")
                }
                guard stage.lifted == item.position else { return }
                stage.follow(value.location, count: items.count)
            }
            .onEnded { _ in
                let stage = app.stage
                defer { stage.release() }
                guard stage.lifted == item.position, stage.phase == .floating else { return }
                land(item, choice: stage.choice)
            }
    }

    private func land(_ item: Item, choice: DragChoice<DragTarget>) {
        let stage = app.stage
        switch choice {
        case .slot(let slot):
            arrange(item.position, at: slot)
            stage.settle(at: slot)
        case .target(let target):
            guard let drop = target.drop else { return stage.returnHome() }
            if dropper.drop([item.position], on: drop) { stage.vanish(into: target) } else { stage.returnHome() }
        case .far:
            stage.returnHome()
        }
    }

    private func arrange(_ position: Int, at slot: Int) {
        let before = items.map(\.position)
        let after = DragModel.moving(position, in: before, to: slot)
        guard after != before else { return }
        app.trace("item.arrange")
        let basis = app.sortOption
        guard let undo = CustomOrderEngine.arrange(after, all: allItems, seenAs: basis, context: context) else { return }
        guard basis != .custom else { return }
        app.sortOption = .custom
        app.notify(SortOption.custom.title) { [app] in
            undo()
            app.sortOption = basis
        }
    }

    private var dropper: StashDropper {
        StashDropper(items: allItems, baskets: baskets, basketLines: basketLines, projects: projects, projectLines: projectLines,
                     context: context, app: app)
    }
}

struct FloatingTileView: View {
    @Environment(AppState.self) private var app
    @State private var origin: CGPoint = .zero

    var body: some View {
        let stage = app.stage
        ZStack(alignment: .topLeading) {
            Color.clear
            if let item = stage.item {
                ItemTile(item: item, selected: false)
                    .frame(width: stage.size.width, height: stage.size.height)
                    .shadow(color: stage.phase == .floating ? Tok.C.ghostShadow : .clear,
                            radius: Tok.Size.ghostShadowBlur / 2, y: Tok.Size.ghostShadowOffset)
                    .scaleEffect(stage.scale)
                    .opacity(stage.fading ? 0 : 1)
                    .offset(x: stage.place.x - origin.x, y: stage.place.y - origin.y)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin = $0 }
    }
}

struct ItemTile: View {
    let item: Item
    let selected: Bool
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step8) {
            ItemThumbnail(item: item, size: 96)
                .frame(maxWidth: .infinity)
            Text(item.name.isEmpty ? "Ohne Namen" : item.name)
                .font(.alfaBodyMedium).foregroundStyle(Tok.C.ink).lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack {
                Text(StashText.join(["#\(item.position)", item.container])).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 2)
                Text((item.isQuantityConfirmed ? "" : "ca. ") + item.quantityText).monospacedDigit()
                    .foregroundStyle(item.isBelowMinimum ? Tok.C.signal : Tok.C.ink3)
                    .lineLimit(1).fixedSize()
            }
            .font(.alfaSmall).foregroundStyle(Tok.C.ink3)
        }
        .padding(Tok.Space.step12)
        .frame(minHeight: Tok.Size.overviewTileHeightSmall + 24)
        .background(Tok.C.well, in: RoundedRectangle(cornerRadius: Tok.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Tok.Radius.card, style: .continuous)
            .strokeBorder(selected ? Tok.C.ink : Color.clear, lineWidth: Tok.Size.selectionRingWidth))
        .offset(y: hovering ? -Tok.Size.tileHoverLift : 0)
        .onHover { hovering = $0 }
        .animation(.alfaHover, value: hovering)
        .contentShape(Rectangle())
    }
}
