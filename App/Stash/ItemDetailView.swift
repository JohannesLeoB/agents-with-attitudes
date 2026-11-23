import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct ItemDetailView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @Bindable var item: Item
    let stack: [Item]
    let allItems: [Item]
    let relations: [Relation]

    @Environment(StashState.self) private var app
    @Environment(\.modelContext) private var context
    @Query(sort: \Basket.created) private var baskets: [Basket]
    @State private var scrolled = false
    @State private var basketAnchor = AnchorBox()
    @State private var tabAnchor = AnchorBox()
    @State private var statusAnchor = AnchorBox()

    private var name: String { item.title(appearance) }

    var body: some View {
        VStack(spacing: 0) {
            head
            CardStack(order: stack.map(\.position), overviewOpen: false) { position, depth in
                if let card = stack.first(where: { $0.position == position }) {
                    CardFace(depth: depth, lacquered: true, last: depth == stack.count - 1, bring: { app.bring(position) }) { ink in
                        cardHead(card, depth: depth, ink: ink)
                    } content: {
                        VStack(spacing: 0) {
                            actions
                            content
                        }
                    }
                }
            } overview: {
                EmptyView()
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if app.isEditing {
            ItemEditorView(item: item, groups: DatasetShape.groups(of: allItems))
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ItemPhoto(item: item, images: app.images)
                    facts
                    switch app.detailTab {
                    case .master: MasterTab(item: item)
                    case .stock: StockTab(item: item)
                    case .media: MediaTab(item: item)
                    case .parts: PartsTab(item: item, allItems: allItems, relations: relations)
                    case .history: HistoryTab(position: item.position)
                    }
                }
                .padding(.bottom, Raster.contentTop)
            }
            .scrollEdge($scrolled)
            .id(item.position)
        }
    }

    private func cardHead(_ card: Item, depth: Int, ink: Color) -> some View {
        let title = card.title(appearance)
        return CardHeader(front: depth == 0, ink: ink, depth: depth) {
            Text(verbatim: Initials.from(title))
        } title: {
            Text(verbatim: title)
                .designText(\.ink, Tokens.TextStyle.bodyEmphasis)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
        } meta: {
            Text(verbatim: Format.join([appearance.item(card.position, ""), card.countText(appearance)]))
        } trailing: {
            if !app.pinned.contains(card.position) {
                CardHeadButton(help: appearance.string("card.pin"), glyph: .pin, ink: ink) { app.pin(card.position) }
            }
            CardHeadButton(help: appearance.string("card.close"), glyph: .close, ink: ink, fills: false) { app.close(card.position) }
        }
    }

    private var head: some View {
        LaneHead(scrolled: scrolled, fold: desk.map { LaneFold(desk: $0, lane: .trailing, name: name) }) {
            HeaderTitle(text: appearance.text("stash.item.lane"))
        }
    }

    /// What the user does with the article, in one row at the top of the card: which view, which status, into a basket, edit, delete.
    private var actions: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
            if !app.isEditing {
                ChoiceButton(label: appearance.text(app.detailTab.key), entries: {
                    DetailTab.allCases.map { option in
                        .row(MenuItem(id: "tab." + option.rawValue, label: appearance.text(option.key), checked: app.detailTab == option) {
                            app.detailTab = option
                        })
                    }
                }, anchor: tabAnchor)
                ChoiceButton(label: Text(verbatim: appearance.string(item.status.key)), entries: { statusEntries }, anchor: statusAnchor)
            }
            Spacer(minLength: 0)
            if !app.isEditing {
                SymbolButton(help: appearance.string("stash.item.basket"), glyph: .basket) {
                    basketAnchor.showMenu(basketEntries)
                }
                .background(AnchorMarker(box: basketAnchor))
            }
            SymbolButton(help: appearance.string(app.isEditing ? "stash.item.done" : "stash.item.edit"), glyph: app.isEditing ? .check : .compose,
                         selected: app.isEditing) { toggleEdit() }
                .keyboardShortcut("e")
            ConfirmPill(question: "stash.item.delete.question", yes: "stash.item.delete", appearance: appearance,
                        onYes: { ItemStore.delete(item, context: context, app: app) }) {
                Glyph(.trash).foregroundStyle(appearance.color(\.signal))
            }
            .disabled(!item.status.allowsDelete)
            .help(Text(verbatim: appearance.string(item.status.allowsDelete ? "stash.item.delete" : "stash.item.deleteLocked")))
        }
        .padding(.horizontal, Raster.markEdge)
        .padding(.vertical, CGFloat(Tokens.Spacing.step8))
    }

    private var statusEntries: [MenuEntry] {
        [.head(id: "status.head", label: appearance.text("stash.item.status"))] + ItemStatus.allCases.map { status in
            .row(MenuItem(id: "status." + status.rawValue, label: Text(verbatim: appearance.string(status.key)),
                          checked: item.status == status) {
                ItemStore.setStatus(item, to: status, context: context, app: app)
            })
        }
    }

    private var basketEntries: [MenuEntry] {
        guard !baskets.isEmpty else {
            return [.head(id: "basket.none", label: appearance.text("stash.item.noBasket"))]
        }
        return baskets.map { basket in
            .row(MenuItem(id: "basket." + basket.uid.uuidString,
                          label: Text(verbatim: basket.name.isEmpty ? appearance.string("stash.unnamed") : basket.name)) {
                BasketStore.add(item, to: basket, context: context)
                app.notify(Phrase("stash.item.basketed", basket.name))
            })
        }
    }

    private var facts: some View {
        HStack(alignment: .top, spacing: Raster.markGap) {
            if item.picture(app.images) == nil {
                PictureMark(image: nil, path: item.glyph, side: Tokens.Size.pictureRow)
            }
            VStack(alignment: .leading, spacing: Raster.listInset) {
                let line = Format.join([item.sku, item.container])
                if !line.isEmpty {
                    Text(verbatim: line).designText(\.inkTertiary, Tokens.TextStyle.caption).lineLimit(2).textSelection(.enabled)
                }
                ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step4)) {
                    if let volts = item.voltageV {
                        StageChip(label: Text(verbatim: NumberText.format(volts) + " V"), inverted: true)
                    }
                    if item.isBroken {
                        StageChip(label: appearance.text("stash.item.broken"), signal: true)
                    }
                    if item.isBelowMinimum {
                        StageChip(label: appearance.text("stash.item.belowMinimum"), signal: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Raster.markEdge)
        .padding(.top, Raster.contentTop)
    }

    private func toggleEdit() {
        if app.isEditing {
            let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if name.isEmpty {
                app.fail(StashError("stash.item.nameRequired"), title: Phrase("stash.item.notDone"))
                return
            }
            context.saveLogged()
            let twins = DuplicateEngine.matches(for: item, in: allItems)
            if !twins.isEmpty {
                let list = twins.map { appearance.item($0.position, $0.name) }.joined(separator: ", ")
                app.notify(.joined([Phrase("stash.item.twin.title"), Phrase("stash.item.twin.text", list)], separator: " \u{00B7} "))
            }
        }
        app.isEditing.toggle()
    }
}
