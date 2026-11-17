import Chrome
import Design
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ItemGhost: View {
    @Environment(\.appearance) private var appearance
    let item: Item
    var extra = 0

    var body: some View {
        HStack(spacing: Tokens.Spacing.step8) {
            ItemThumbnail(item: item, size: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.name.isEmpty ? "Ohne Namen" : item.name).font(.face(Tokens.TextSize.body, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.ink)).lineLimit(2)
                Text("#\(item.position) · \(item.quantityText)").font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary)).lineLimit(1)
            }
            if extra > 0 {
                Text("+\(extra)").font(.face(Tokens.TextSize.small, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.onInverse))
                    .padding(.horizontal, 6).frame(height: 18).background(appearance.color(\.inverse), in: Capsule())
            }
        }
        .padding(Tokens.Spacing.step8)
        .frame(width: 240, alignment: .leading)
        .background(appearance.color(\.sheet), in: RoundedRectangle(cornerRadius: Tokens.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.card, style: .continuous).strokeBorder(appearance.color(\.ghostRing), lineWidth: Tokens.Size.hairline))
        .shadow(color: appearance.color(\.ghostShadow), radius: Tokens.Size.ghostShadowBlur / 2, y: Tokens.Size.ghostShadowOffset)
        .padding(Tokens.Spacing.step12)
    }
}

extension View {
    func itemDraggable(_ item: Item) -> some View {
        draggable(ItemDragPayload(positions: [item.position])) { ItemGhost(item: item) }
    }
}

struct ItemDropTarget: ViewModifier {
    var accepts = true
    var springLoaded: (() -> Void)?
    let onDrop: ([Int]) -> Bool

    @State private var targeted = false
    @State private var loadTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .dropDestination(for: ItemDragPayload.self) { payloads, _ in
                loadTask?.cancel()
                guard accepts else { return false }
                let positions = payloads.filter(\.isValid).flatMap(\.positions)
                return positions.isEmpty ? false : onDrop(positions)
            } isTargeted: { inside in
                targeted = inside
                loadTask?.cancel()
                guard inside, let springLoaded else { return }
                loadTask = Task {
                    try? await Task.sleep(for: .seconds(Tokens.Duration.springLoad))
                    guard !Task.isCancelled else { return }
                    await MainActor.run { springLoaded() }
                }
            }
            .modifier(DropGlow(on: targeted && accepts))
    }
}

struct DropGlow: ViewModifier {
    let on: Bool
    @Environment(\.appearance) private var appearance

    func body(content: Content) -> some View {
        content
            .overlay {
                if on {
                    RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous)
                        .strokeBorder(appearance.color(\.ink), lineWidth: Tokens.Size.selectionRingWidth)
                        .background(appearance.color(\.hover), in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .scaleEffect(on ? CGFloat(Tokens.Scale.dropTarget) : 1)
            .animation(appearance.still ? nil : .spring(Tokens.Spring.target), value: on)
    }
}

struct DragSpot: ViewModifier {
    let target: DragTarget?
    @Environment(AppState.self) private var app

    func body(content: Content) -> some View {
        if let target {
            content
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { app.stage.targets[target] = $0 }
                .onDisappear { app.stage.targets[target] = nil }
                .modifier(DropGlow(on: target.drop != nil && app.stage.choice == .target(target)))
        } else {
            content
        }
    }
}

extension View {
    func dragSpot(_ target: DragTarget?) -> some View {
        modifier(DragSpot(target: target))
    }
}

extension View {
    func itemDropTarget(accepts: Bool = true, springLoaded: (() -> Void)? = nil, onDrop: @escaping ([Int]) -> Bool) -> some View {
        modifier(ItemDropTarget(accepts: accepts, springLoaded: springLoaded, onDrop: onDrop))
    }
}

@MainActor
struct StashDropper {
    let items: [Item]
    let baskets: [Basket]
    let basketLines: [BasketLine]
    let projects: [Project]
    let projectLines: [ProjectLine]
    let context: ModelContext
    let app: AppState

    func drop(_ positions: [Int], on target: DropTarget) -> Bool {
        app.trace("item.drop")
        do {
            let outcome = try DropEngine.apply(positions: positions, to: target, items: items, baskets: baskets, basketLines: basketLines,
                                               projects: projects, projectLines: projectLines, context: context)
            app.notify(outcome.message, undo: outcome.undo)
            return outcome.changed > 0
        } catch {
            app.fail(error, title: "Ablegen nicht möglich")
            return false
        }
    }
}
