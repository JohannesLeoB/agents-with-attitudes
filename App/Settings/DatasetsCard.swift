import Chrome
import Design
import Stash
import SwiftUI

struct DatasetsCard: View {
    @Environment(\.appearance) private var appearance
    let areas: AreaBoard
    @State private var kassetteURLs: [URL]?

    var body: some View {
        VStack(spacing: 0) {
            if areas.ids.isEmpty {
                BlockNote(text: appearance.text("settings.datasets.none"))
            }
            ForEach(areas.ids, id: \.self) { id in
                if let shelf = areas.shelves[id] {
                    AreaSection(areas: areas, id: id, shelf: shelf)
                }
            }
            HStack {
                Spacer(minLength: 0)
                TextButton(label: appearance.text("stash.area.fromKassette"), kind: .neutral) {
                    kassetteURLs = SourceSetupView.pick(folder: "Kassetten", title: appearance.string("stash.area.fromKassette.title"))
                }
                TextButton(label: appearance.text("stash.area.new"), kind: .neutral) {
                    areas.create(title: areas.freeTitle(appearance.string("stash.area.newTitle")))
                }
            }
            .sheet(isPresented: Binding(get: { kassetteURLs != nil }, set: { if !$0 { kassetteURLs = nil } })) {
                SourceSetupView(title: appearance.string("stash.area.fromKassette.title"), urls: kassetteURLs ?? [],
                                commit: { areas.create(from: $0, table: $1, mapping: $2, name: $3)?.result }) { kassetteURLs = nil }
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.vertical, CGFloat(Tokens.Spacing.step12))
        }
    }
}

struct AreaSection: View {
    @Environment(\.appearance) private var appearance
    let areas: AreaBoard
    let id: String
    let shelf: StashShelf
    @State private var draft = ""
    @State private var sourceURLs: [URL]?
    @State private var airtable = false

    private var title: String { areas.title(id) ?? appearance.string("app.stash") }

    var body: some View {
        VStack(spacing: 0) {
            SettingsRow(label: Text(verbatim: areas.mark(id)), sub: appearance.text("stash.area.head")) {
                ValueField(text: $draft, labelKey: "stash.area.name", prompt: Text(verbatim: title)) {
                    if draft != title { areas.rename(id, to: draft) }
                    draft = title
                }
                if areas.removable(id) {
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
            ForEach(shelf.datasets) { dataset in
                DatasetLine(shelf: shelf, dataset: dataset, current: dataset.id == shelf.currentID,
                            first: dataset.id == shelf.space.first.id)
            }
            HStack {
                Spacer(minLength: 0)
                if !AirtablePickSheet.ports(shelf).isEmpty {
                    TextButton(label: appearance.text("settings.datasets.fromAirtable"), kind: .neutral) { airtable = true }
                }
                TextButton(label: appearance.text("settings.datasets.fromSource"), kind: .neutral) { sourceURLs = SourceSetupView.pick() }
                TextButton(label: appearance.text("settings.datasets.add"), kind: .neutral) { shelf.create() }
            }
            .sheet(isPresented: Binding(get: { sourceURLs != nil }, set: { if !$0 { sourceURLs = nil } })) {
                SourceSetupView(shelf: shelf, urls: sourceURLs ?? []) { sourceURLs = nil }
            }
            .sheet(isPresented: $airtable) {
                AirtablePickSheet(shelf: shelf, ports: AirtablePickSheet.ports(shelf)) { airtable = false }
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.vertical, CGFloat(Tokens.Spacing.step12))
        }
        .onAppear { draft = title }
        .onChange(of: title) { _, now in draft = now }
    }
}

struct DatasetLine: View {
    @Environment(\.appearance) private var appearance
    let shelf: StashShelf
    let dataset: StashDataset
    let current: Bool
    let first: Bool
    @State private var draft = ""

    var body: some View {
        VStack(spacing: 0) {
            SettingsRow(label: Text(verbatim: dataset.mark), sub: sub) {
                ValueField(text: $draft, labelKey: "settings.datasets.name", prompt: Text(verbatim: dataset.name)) {
                    shelf.rename(dataset.id, to: draft)
                    draft = shelf.datasets.first { $0.id == dataset.id }?.name ?? draft
                }
                if !current {
                    TextButton(label: appearance.text("settings.datasets.open"), kind: .neutral) { shelf.choose(dataset.id) }
                }
                if !first {
                    ConfirmPill(
                        label: appearance.text("settings.datasets.remove"),
                        question: appearance.text("settings.datasets.remove.question"),
                        yes: appearance.text("settings.datasets.remove"),
                        no: appearance.text("confirm.no"),
                        holdHint: Text(verbatim: appearance.format("settings.confirm.hold", appearance.string("settings.datasets.remove"))),
                        showsProgress: false,
                        onYes: { shelf.remove(dataset.id) }
                    )
                    .rowPill()
                }
            }
            if let link = shelf.link(of: dataset.id) {
                DatasetLinkRows(shelf: shelf, id: dataset.id, link: link)
            }
        }
        .onAppear { draft = dataset.name }
        .onChange(of: dataset.name) { _, name in draft = name }
    }

    private var sub: Text? {
        var parts: [String] = []
        if current { parts.append(appearance.string("settings.datasets.current")) }
        if let link = shelf.link(of: dataset.id) { parts.append(link.title + " \u{00B7} " + state) }
        return parts.isEmpty ? nil : Text(verbatim: parts.joined(separator: " \u{00B7} "))
    }

    private var state: String {
        let status = shelf.status[dataset.id]
        if case .idle(let last) = status, let last { return appearance.format("settings.datasets.link.last", Self.clock(last)) }
        if let hint = status?.hint { return hint }
        guard let last = shelf.stand(of: dataset.id).lastPull else { return appearance.string("settings.datasets.link.never") }
        return appearance.format("settings.datasets.link.last", Self.clock(last))
    }

    static func clock(_ date: Date) -> String {
        Calendar.current.isDateInToday(date)
            ? date.formatted(date: .omitted, time: .shortened)
            : date.formatted(.dateTime.day().month(.twoDigits).hour().minute())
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
        SettingsRow(label: appearance.text("settings.datasets.link.cadence")) {
            ChoiceButton(label: Text(verbatim: DatasetCadence.title(link.cadence, in: appearance))) {
                DatasetCadence.allCases.map { option in
                    .row(MenuItem(id: option.rawValue, label: appearance.text(option.key),
                                  check: option.seconds == link.cadence ? appearance.text(SettingsKeys.menuCheck) : nil) {
                        shelf.setCadence(id, seconds: option.seconds)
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
        SettingsRow(label: appearance.text("settings.datasets.link.autoApply"), sub: appearance.text("settings.datasets.link.autoApply.sub")) {
            ToggleSwitch(isOn: Binding(get: { link.autoApply }, set: { shelf.setAutoApply(id, $0) }), labelKey: "settings.datasets.link.autoApply")
        }
    }
}
