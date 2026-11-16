import SwiftUI

struct MiddleLane: View {
    let allItems: [Item]
    let filter: SidebarFilter
    let relations: [Relation]

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context

    private var visible: [Item] {
        let shown = SearchEngine.visibleItems(allItems, filter: filter, query: app.search, sort: app.sortOption)
        guard app.pickedShown, !app.picked.isEmpty else { return shown }
        return shown.filter { app.picked.contains($0.position) }
    }

    var body: some View {
        @Bindable var app = app
        VStack(spacing: 0) {
            LaneHeader(title: filter.title, subtitle: "\(visible.count) von \(allItems.count) Artikeln") {
                if app.viewMode != .table {
                    Menu {
                        Picker("Sortierung", selection: $app.sortOption) {
                            ForEach(SortOption.allCases) { Text($0.title).tag($0) }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down").font(.system(size: 13)).foregroundStyle(Tok.C.ink2)
                            .frame(width: Tok.Space.step28, height: Tok.Space.step28)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("Sortierung")
                }
                if app.viewMode == .stacks {
                    Menu {
                        Picker("Gruppieren nach", selection: $app.groupBy) {
                            ForEach(GroupBy.allCases) { Text($0.title).tag($0) }
                        }
                    } label: {
                        Image(systemName: "square.stack.3d.up").font(.system(size: 13)).foregroundStyle(Tok.C.ink2)
                            .frame(width: Tok.Space.step28, height: Tok.Space.step28)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("Gruppieren nach")
                }
                AlfaIconButton(symbol: "plus", help: "Neuen Artikel anlegen (⌘N)") {
                    ItemActions.add(items: allItems, filter: filter, context: context, app: app)
                }
                .keyboardShortcut("n")
            }

            HStack(spacing: Tok.Space.step8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(Tok.C.ink3)
                    TextField("Name, Tag, Hersteller, EAN …", text: $app.search)
                        .textFieldStyle(.plain)
                        .font(.alfaBody)
                    if !app.search.isEmpty {
                        Button { app.search = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(Tok.C.ink3)
                        }
                        .buttonStyle(.plain)
                        .help("Suche leeren")
                    }
                }
                .padding(.horizontal, Tok.Space.step8)
                .frame(height: Tok.Space.step28)
                .background(Tok.C.well, in: RoundedRectangle(cornerRadius: Tok.Radius.capsule, style: .continuous))

                AlfaSegmented(options: ViewMode.allCases, selection: $app.viewMode,
                              title: { $0.title }, symbol: { $0.symbol }, iconOnly: true)
                    .labelStyle(.iconOnly)
            }
            .padding(.horizontal, Tok.Space.step12)
            .padding(.vertical, Tok.Space.step8)

            if !app.picked.isEmpty {
                PickedBar(count: app.picked.count, shown: $app.pickedShown) { app.picked = [] }
                    .padding(.horizontal, Tok.Space.step12)
                    .padding(.bottom, Tok.Space.step8)
            }

            Group {
                if visible.isEmpty {
                    emptyState
                } else {
                    switch app.viewMode {
                    case .table: ItemTableView(items: visible)
                    case .tiles: ItemTilesView(items: visible, allItems: allItems)
                    case .stacks: ItemStacksView(items: visible)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var emptyState: some View {
        VStack(spacing: Tok.Space.step8) {
            Image(systemName: "magnifyingglass").font(.system(size: 22, weight: .light)).foregroundStyle(Tok.C.mark)
            Text("Keine Treffer").font(.alfaBodyMedium).foregroundStyle(Tok.C.ink)
            Text("Passe Suche oder Filter an.").font(.alfaSmall).foregroundStyle(Tok.C.ink3)
        }
    }
}
