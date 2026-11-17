import Chrome
import Core
import Design
import Hub
import Stash
import SwiftUI

struct DatasetsCard: View {
    @Environment(\.appearance) private var appearance
    let areas: AreaBoard
    let state: SettingsState

    private var packs: [PackInfo] {
        areas.ids.lazy.compactMap { areas.shelves[$0]?.installedPacks }.first ?? []
    }

    var body: some View {
        let packs = packs
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                ForEach(areas.ids, id: \.self) { id in
                    if let shelf = areas.shelves[id] {
                        AreaSection(areas: areas, state: state, id: id, shelf: shelf, packs: packs)
                            .id(id)
                    } else {
                        VStack(spacing: 0) {
                            BlockHead(text: Text(verbatim: areas.title(id) ?? ""))
                            BlockNote(text: appearance.text("stash.area.broken"))
                            FieldRow(label: Text(verbatim: areas.title(id) ?? "")) {
                                AreaRemovePill(areas: areas, id: id)
                            }
                        }
                        .id(id)
                    }
                }
                PackBlock(packs: packs)
            }
            .onAppear {
                for shelf in areas.shelves.values { shelf.refreshPacks() }
            }
            .onChange(of: areas.focus, initial: true) { _, focus in
                guard let focus else { return }
                areas.focus = nil
                Task { @MainActor in proxy.scrollTo(focus, anchor: .top) }
            }
        }
    }
}

struct AreaSection: View {
    @Environment(\.appearance) private var appearance
    let areas: AreaBoard
    let state: SettingsState
    let id: String
    let shelf: StashShelf
    let packs: [PackInfo]
    @State private var draft = ""
    @State private var sourceURLs: [URL]?
    @State private var airtable = false

    private var title: String { areas.title(id) ?? appearance.string("app.stash") }

    var body: some View {
        VStack(spacing: 0) {
            BlockHead(text: Text(verbatim: title))
            BlockNote(text: Text(verbatim: summary))
            FieldRow(label: appearance.text("stash.area.name")) {
                ValueField(text: $draft, labelKey: "stash.area.name", prompt: Text(verbatim: title)) {
                    if draft != title { areas.rename(id, to: draft) }
                    draft = title
                }
                if areas.removable(id) {
                    AreaRemovePill(areas: areas, id: id)
                }
            }
            BlockHead(key: "settings.datasets.head")
            ForEach(shelf.datasets) { dataset in
                DatasetBlock(shelf: shelf, dataset: dataset, packs: packs)
            }
            FoldingActions(actions: [
                FoldingAction(id: "add", label: appearance.text("settings.datasets.add")) { shelf.create() },
                FoldingAction(id: "airtable", label: appearance.text("settings.datasets.fromAirtable")) { airtable = true },
                FoldingAction(id: "folder", label: appearance.text("settings.datasets.fromFolder")) {
                    if let url = MediaFolderPicker.pick(appearance) { shelf.connect(folder: url) }
                },
                FoldingAction(id: "source", label: appearance.text("settings.datasets.fromSource")) { sourceURLs = SourceSetupView.pick() },
            ], moreHelp: appearance.string("settings.action.more"))
            .frame(maxWidth: .infinity, alignment: .trailing)
            .sheet(isPresented: Binding(get: { sourceURLs != nil }, set: { if !$0 { sourceURLs = nil } })) {
                SourceSetupView(shelf: shelf, urls: sourceURLs ?? []) { sourceURLs = nil }
            }
            .sheet(isPresented: $airtable) {
                AirtablePickSheet(shelf: shelf, ports: AirtablePickSheet.ports(shelf), openConnections: {
                    airtable = false
                    state.select(.connections, showing: AirtableDatasetAdapter.kind)
                }) { airtable = false }
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.vertical, CGFloat(Tokens.Spacing.step12))
        }
        .onAppear { draft = title }
        .onChange(of: title) { _, now in draft = now }
    }

    private var summary: String {
        let count = shelf.datasets.count
        let datasets = count == 1 ? appearance.string("settings.area.datasets.one")
            : appearance.format("settings.area.datasets.other", Format.number(count))
        let on = Set(shelf.datasets.flatMap(\.packs).map { $0.lowercased() })
        let active = packs.filter { on.contains($0.id.lowercased()) }.count
        guard active > 0 else { return datasets }
        let packs = active == 1 ? appearance.string("settings.area.packs.one")
            : appearance.format("settings.area.packs.other", Format.number(active))
        return datasets + " \u{00B7} " + packs
    }
}

struct AreaRemovePill: View {
    @Environment(\.appearance) private var appearance
    let areas: AreaBoard
    let id: String

    var body: some View {
        ConfirmPill(
            label: appearance.text("stash.area.remove"),
            question: appearance.text("stash.area.remove.question"),
            yes: appearance.text("stash.area.remove"),
            no: appearance.text("confirm.no"),
            holdHint: Text(verbatim: appearance.format("settings.confirm.hold", appearance.string("stash.area.remove"))),
            showsProgress: false,
            onYes: { areas.remove(id) }
        )
        .rowPill()
    }
}

struct DatasetLinkRows: View {
    @Environment(\.appearance) private var appearance
    let shelf: StashShelf
    let id: String
    let link: DatasetLink
    @State private var reviewing = false

    private var pulling: Bool { shelf.status[id]?.isPulling ?? false }

    var body: some View {
        FieldRow(label: appearance.text("settings.datasets.link.cadence")) {
            ChoiceButton(label: appearance.text((CadenceChoice(link.cadence) ?? .manual).key)) {
                DatasetLink.choices.map { option in
                    .row(MenuItem(id: option.rawValue, label: appearance.text(option.key),
                                  check: option.cadence == link.cadence ? appearance.text(SettingsKeys.menuCheck) : nil) {
                        shelf.setCadence(id, option.cadence)
                    })
                }
            }
            TextButton(label: appearance.text(pulling ? "settings.link.working" : "settings.sync.now"), kind: .neutral, disabled: pulling) {
                Task { await shelf.pull(id) }
            }
            TextButton(label: appearance.text("settings.datasets.link.open"), kind: .neutral) { reviewing = true }
        }
        .sheet(isPresented: $reviewing) {
            SyncSheet(shelf: shelf, id: id) { reviewing = false }
        }
        FieldRow(label: appearance.text("settings.datasets.link.autoApply"), sub: appearance.text("settings.datasets.link.autoApply.sub")) {
            ToggleSwitch(isOn: Binding(get: { link.autoApply }, set: { shelf.setAutoApply(id, $0) }), labelKey: "settings.datasets.link.autoApply")
        }
    }
}
