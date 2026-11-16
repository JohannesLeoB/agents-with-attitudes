import Chrome
import Design
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ItemGhost: View {
    let item: Item
    var extra = 0

    var body: some View {
        HStack(spacing: Tok.Space.step8) {
            ItemThumbnail(item: item, size: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.name.isEmpty ? "Ohne Namen" : item.name).font(.alfaBodyMedium).foregroundStyle(Tok.C.ink).lineLimit(2)
                Text("#\(item.position) · \(item.quantityText)").font(.alfaSmall).foregroundStyle(Tok.C.ink3).lineLimit(1)
            }
            if extra > 0 {
                Text("+\(extra)").font(.alfaSmallMedium).foregroundStyle(Tok.C.onInv)
                    .padding(.horizontal, 6).frame(height: 18).background(Tok.C.inv, in: Capsule())
            }
        }
        .padding(Tok.Space.step8)
        .frame(width: 240, alignment: .leading)
        .background(Tok.C.sheet, in: RoundedRectangle(cornerRadius: Tok.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Tok.Radius.card, style: .continuous).strokeBorder(Tok.C.ghostRing, lineWidth: Tok.Size.hairline))
        .shadow(color: Tok.C.ghostShadow, radius: Tok.Size.ghostShadowBlur / 2, y: Tok.Size.ghostShadowOffset)
        .padding(Tok.Space.step12)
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
                    RoundedRectangle(cornerRadius: Tok.Radius.row, style: .continuous)
                        .strokeBorder(Tok.C.ink, lineWidth: Tok.Size.selectionRingWidth)
                        .background(Tok.C.hover, in: RoundedRectangle(cornerRadius: Tok.Radius.row, style: .continuous))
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
