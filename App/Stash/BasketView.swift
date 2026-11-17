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
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var showCheckout = false
    @State private var showAdd = false
    @State private var renaming = false
    @State private var scrolled = false
    @FocusState private var nameFocus: Bool

    private var mine: [BasketLine] { lines.filter { $0.basketUID == basket.uid }.sorted { $0.position < $1.position } }

    private var title: String { basket.name.isEmpty ? appearance.string("stash.item.unnamed") : basket.name }

    var body: some View {
        let shown = mine
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, lane: .center, fold: StashFold.lane(desk, .center, title)) {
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
                    showCheckout = true
                }
            }
            if shown.isEmpty {
                ContentPlaceholder(kind: .empty, text: appearance.text("stash.basket.empty"),
                                   glyph: { Glyph(path: StashGlyph.path("basket") ?? Icon.inbox.path) }, action: { EmptyView() })
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(shown) { line in row(line) }
                    }
                    .padding(.horizontal, Raster.listInset)
                    .padding(.vertical, Raster.contentTop)
                }
                .scrollEdge($scrolled)
            }
        }
        .itemDropTarget { positions in
            StashDropper(items: items, baskets: [basket], basketLines: lines, projects: [], projectLines: [], context: context, app: app)
                .drop(positions, on: .basket(basket.uid))
        }
        .onChange(of: basket.name) { _, _ in context.saveLogged() }
        .onChange(of: nameFocus) { _, now in if !now { renaming = false } }
        .sheet(isPresented: $showCheckout) {
            CheckoutSheet(basket: basket, lines: mine, items: items, nextReceiptNumber: (checkouts.map(\.receiptNumber).max() ?? 0) + 1)
        }
        .sheet(isPresented: $showAdd) {
            AddToBasketSheet(basket: basket, items: items)
        }
    }

    private var menu: [MenuEntry] {
        [
            .row(MenuItem(id: "basket.rename", label: appearance.text("stash.basket.rename")) { renaming = true }),
            .row(MenuItem(id: "basket.delete", label: appearance.text("stash.basket.delete"), danger: true) { delete() }),
        ]
    }

    private func delete() {
        for line in lines where line.basketUID == basket.uid { context.delete(line) }
        context.delete(basket)
        context.saveLogged()
        app.workspace = .items(.all)
    }

    private func row(_ line: BasketLine) -> some View {
        let item = items.first { $0.position == line.position }
        let have = item?.quantity ?? 0
        let short = have < line.qty
        return LaneRow(path: StashGlyph.path(MainCategory.symbol(for: item?.mainCategory ?? "")),
                       label: Text(verbatim: "#\(line.position) \(item?.name ?? "")"), selected: app.selectedPosition == line.position,
                       count: Format.number(have),
                       countTone: app.selectedPosition == line.position ? \.onInverseSecondary : short ? \.signal : \.inkTertiary,
                       action: { app.select(line.position) }) {
            QuantityStepper(value: Binding(get: { line.qty }, set: { line.qty = max(1, $0); context.saveLogged() }))
            SymbolButton(help: appearance.string("stash.basket.remove"), glyph: .minus, side: Tokens.Size.chipHeight, tone: \.signal) {
                context.delete(line)
                context.saveLogged()
            }
        }
    }
}
