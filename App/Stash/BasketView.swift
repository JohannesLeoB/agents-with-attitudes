import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct BasketView: View {
    @Bindable var basket: Basket
    let lines: [BasketLine]
    let items: [Item]
    let checkouts: [Checkout]

    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @Environment(StashState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.session) private var session
    @State private var checkoutAnchor = AnchorBox()
    @State private var showCheckout = false
    @State private var showAdd = false
    @State private var renaming = false
    @State private var scrolled = false
    @FocusState private var nameFocus: Bool

    private var mine: [BasketLine] { lines.filter { $0.basketUID == basket.uid }.sorted { $0.position < $1.position } }

    private var title: String { basket.name.isEmpty ? appearance.string("stash.unnamed") : basket.name }

    var body: some View {
        let shown = mine
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, view: shown.isEmpty ? nil : layoutTool, fold: desk.map { LaneFold(desk: $0, lane: .center, name: title) }) {
                if renaming {
                    InputField(text: $basket.name, placeholder: appearance.text("stash.basket.name"), labelKey: "stash.basket.name", focus: $nameFocus)
                        .onSubmit { renaming = false }
                        .onKeyPress(.escape) {
                            renaming = false
                            return .handled
                        }
                        .onAppear { nameFocus = true }
                } else {
                    HeaderTitle(text: Text(verbatim: title), count: Format.number(shown.count), menuTitle: appearance.text("stash.basket.menu"),
                                menu: { menu })
                }
            } actions: {
                SymbolButton(help: appearance.string("stash.basket.add"), glyph: .plus) { showAdd = true }
                TextButton(label: appearance.text("stash.basket.checkout"), kind: .accent, size: .compact, disabled: shown.isEmpty) {
                    checkoutAnchor.showMenu(checkoutEntries)
                }
                .background(AnchorMarker(box: checkoutAnchor))
            }
            if shown.isEmpty {
                ContentPlaceholder(kind: .empty, text: appearance.text("stash.basket.empty"),
                                   glyph: { Glyph(.basket) })
            } else {
                RowsOrTiles(items: shown, layout: app.basketTiles ? .tiles : .rows, size: .small) { line in
                    row(line)
                } tile: { line in
                    tile(line)
                }
            }
        }
        .readsScrollEdge($scrolled)
        .itemDropTarget { positions in
            ItemDropAction(items: items, baskets: [basket], basketLines: lines, projects: [], projectLines: [], context: context, app: app)
                .drop(positions, on: .basket(basket.uid))
        }
        .onChange(of: basket.name) { _, _ in context.saveLogged() }
        .onChange(of: nameFocus) { _, now in if !now { renaming = false } }
        .sheet(isPresented: $showCheckout) {
            CheckoutSheet(basket: basket, lines: mine, items: items, nextNumber: (checkouts.map(\.receiptNumber).max() ?? 0) + 1)
        }
        .sheet(isPresented: $showAdd) {
            AddToBasketSheet(basket: basket, items: items)
        }
    }

    private var checkoutEntries: [MenuEntry] {
        let picked = mine.compactMap { line in items.first { $0.position == line.position } }
        let receipt = MenuEntry.row(MenuItem(id: "basket.receipt", label: appearance.text("stash.basket.receipt")) { showCheckout = true })
        return StashExport(app: app, appearance: appearance).checkout(picked, targets: session?.assembly.checkout.targets ?? [], first: [receipt])
    }

    private var layoutTool: HeadTool {
        HeadTool.layout(app.basketTiles ? .tiles : .rows, appearance: appearance) { app.basketTiles.toggle() }
    }

    @ViewBuilder
    private func tile(_ line: BasketLine) -> some View {
        if let item = items.first(where: { $0.position == line.position }) {
            ItemThumbnail(item: item, images: app.images, side: Tokens.Size.fileThumbWidth) { picture in
                PictureTile(image: picture, path: item.glyph, title: Text(verbatim: item.title(appearance)),
                            meta: Text(verbatim: appearance.item(item.position, "")),
                            badge: Text(verbatim: appearance.format("stash.basket.tileCount", Format.number(line.qty), Format.number(item.quantity))),
                            selected: app.selectedPosition == line.position)
            }
            .help(Text(verbatim: item.title(appearance)))
            .onTapGesture { app.select(line.position) }
        }
    }

    private var menu: [MenuEntry] {
        [
            .row(MenuItem(id: "basket.rename", label: appearance.text("stash.basket.rename")) { renaming = true }),
            .row(MenuItem(id: "basket.delete", label: appearance.text("stash.basket.delete"), danger: true) { delete() }),
        ]
    }

    private func delete() {
        BasketStore.delete(basket, context: context)
        app.workspace = .items(.all)
    }

    private func row(_ line: BasketLine) -> some View {
        let item = items.first { $0.position == line.position }
        let have = item?.quantity ?? 0
        let short = have < line.qty
        return LaneRow(path: GroupIcons.icon(for: item?.mainCategory ?? "").path,
                       label: Text(verbatim: appearance.item(line.position, item?.name ?? "")), selected: app.selectedPosition == line.position,
                       count: Format.number(have),
                       attention: short,
                       action: { app.select(line.position) }) {
            CountStepper(value: Binding(get: { line.qty }, set: { line.qty = $0; context.saveLogged() }), in: StockSteps.lineRange, label: appearance.text("stash.field.quantity"))
            RowActions {
                RowAction(help: appearance.string("stash.basket.remove"), glyph: .minus) {
                    context.delete(line)
                    context.saveLogged()
                }
            }
        }
    }
}
