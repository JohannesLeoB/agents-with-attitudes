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
    @State private var scroll = ScrollPosition()
    @State private var edgeScroll: Task<Void, Never>?

    private static let columnMinimum = Tokens.Size.overviewTileMinWidthSmall
    private static let gap = Double(Raster.listInset)

    private var displayed: [Item] {
        guard let lifted = app.stage.lifted, let slot = app.stage.choice.slot else { return items }
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        return DragModel.moving(lifted, in: items.map(\.position), to: slot).compactMap { byPosition[$0] }
    }

    var body: some View {
        let shown = displayed
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Self.columnMinimum), spacing: Self.gap)], spacing: Self.gap) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, item in
                    ItemTile(item: item, selected: app.selectedPosition == item.position)
                        .opacity(app.stage.opacity(of: item.position))
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { app.stage.grid.itemHeight = $0 }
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
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                app.stage.gridOrigin = frame.origin
                app.stage.grid.width = frame.width
            }
            .padding(.horizontal, Raster.listInset)
            .padding(.vertical, Raster.contentTop)
        }
        .scrollEdge()
        .scrollPosition($scroll)
        .onScrollGeometryChange(for: ScrollSpan.self) { geometry in
            let lower = -geometry.contentInsets.top
            let upper = geometry.contentSize.height + geometry.contentInsets.bottom - geometry.containerSize.height
            return ScrollSpan(offset: geometry.contentOffset.y, lower: lower, upper: upper)
        } action: { _, span in
            app.stage.scrollSpan = span
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { app.stage.gridBounds = $0 }
        .eventMonitor(.keyDown, active: app.stage.phase == .floating) { sample in
            guard sample.event.charactersIgnoringModifiers == "\u{1b}" else { return false }
            app.stage.cancel()
            return true
        }
        .onChange(of: items.count, initial: true) { _, count in
            app.stage.grid.minimum = Self.columnMinimum
            app.stage.grid.spacing = Self.gap
            app.stage.grid.count = count
        }
        .onDisappear {
            stopEdgeScroll()
            app.stage.end()
            app.stage.gridBounds = .null
        }
    }

    private func startEdgeScroll() {
        guard edgeScroll == nil, app.stage.edgeScrollSpeed != 0 else { return }
        edgeScroll = Task { @MainActor in
            let clock = ContinuousClock()
            var last = clock.now
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Tokens.Duration.edgeScrollTick))
                let now = clock.now
                let elapsed = (now - last) / .seconds(1)
                last = now
                let stage = app.stage
                let speed = stage.edgeScrollSpeed
                guard !Task.isCancelled, speed != 0 else { break }
                let next = stage.scrollSpan.moved(by: speed * CGFloat(elapsed))
                if next != stage.scrollSpan.offset { scroll.scrollTo(y: next) }
            }
            if !Task.isCancelled { edgeScroll = nil }
        }
    }

    private func stopEdgeScroll() {
        edgeScroll?.cancel()
        edgeScroll = nil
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
                stage.follow(value.location)
                startEdgeScroll()
            }
            .onEnded { _ in
                let stage = app.stage
                stopEdgeScroll()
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
        if basis != .custom { app.sortOption = .custom }
        app.notify(SortOption.custom.title) { [app] in
            undo()
            if app.sortOption == .custom { app.sortOption = basis }
        }
    }

    private var dropper: StashDropper {
        StashDropper(items: allItems, baskets: baskets, basketLines: basketLines, projects: projects, projectLines: projectLines,
                     context: context, app: app)
    }
}

struct FloatingTileView: View {
    @Environment(\.appearance) private var appearance
    @Environment(AppState.self) private var app
    @State private var origin: CGPoint = .zero

    var body: some View {
        let stage = app.stage
        ZStack(alignment: .topLeading) {
            Color.clear
            if let item = stage.item {
                ItemTile(item: item, selected: false)
                    .frame(width: stage.size.width, height: stage.size.height)
                    .shadow(color: stage.phase == .floating ? appearance.color(\.ghostShadow) : .clear,
                            radius: Tokens.Size.ghostShadowBlur / 2, y: Tokens.Size.ghostShadowOffset)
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
    @Environment(\.appearance) private var appearance
    let item: Item
    let selected: Bool
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.step8) {
            ItemThumbnail(item: item, size: 96)
                .frame(maxWidth: .infinity)
            Text(item.name.isEmpty ? "Ohne Namen" : item.name)
                .font(.face(Tokens.TextSize.body, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.ink)).lineLimit(2, reservesSpace: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack {
                Text(StashText.join(["#\(item.position)", item.container])).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 2)
                Text((item.isQuantityConfirmed ? "" : "ca. ") + item.quantityText).monospacedDigit()
                    .foregroundStyle(item.isBelowMinimum ? appearance.color(\.signal) : appearance.color(\.inkTertiary))
                    .lineLimit(1).fixedSize()
            }
            .font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary))
        }
        .padding(Raster.rowInset)
        .frame(minHeight: Tokens.Size.overviewTileHeightSmall)
        .background(appearance.color(\.well), in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous)
            .strokeBorder(selected ? appearance.color(\.ink) : Color.clear, lineWidth: Tokens.Size.selectionRingWidth))
        .offset(y: hovering ? -Tokens.Size.tileHoverLift : 0)
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
        .contentShape(Rectangle())
    }
}
