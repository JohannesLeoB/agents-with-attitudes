import Chrome
import Core
import Design
import Hub
import Stash
import SwiftUI

struct AreaCard: View {
    static let fallbackKey = "area.stash"

    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    let id: String
    @State private var draft = ""

    private var areas: AreaBoard { context.areas }

    private var title: String { areas.title(id) ?? appearance.string(Self.fallbackKey) }

    var body: some View {
        VStack(spacing: 0) {
            if let shelf = areas.shelves[id] {
                BlockNote(text: Text(verbatim: AreaCard.summary(shelf, packs: context.packs, appearance: appearance)))
                FieldRow(label: appearance.text("stash.area.name")) {
                    ValueField(text: $draft, labelKey: "stash.area.name", prompt: Text(verbatim: title)) {
                        if draft != title { areas.rename(id, to: draft) }
                        draft = title
                    }
                }
                BlockHead(key: "settings.datasets.head")
                ForEach(shelf.datasets) { dataset in
                    FieldRow(label: Text(verbatim: dataset.name), sub: sub(dataset, shelf: shelf), line: dataset.id != shelf.datasets.last?.id) {
                        TextButton(label: appearance.text("settings.area.dataset.view"), kind: .neutral) {
                            context.state.show(.dataset(area: id, dataset: dataset.id))
                        }
                    }
                }
            } else {
                BlockNote(text: appearance.text("stash.area.broken"))
            }
        }
        .onAppear {
            draft = title
            areas.shelves[id]?.refreshPacks()
        }
        .onChange(of: title) { _, now in draft = now }
    }

    private func sub(_ dataset: Dataset, shelf: DatasetShelf) -> Text {
        let parts = [dataset.mark] + (dataset.id == shelf.currentID ? [appearance.string("settings.datasets.current")] : [])
        return Text(verbatim: parts.joined(separator: " \u{00B7} "))
    }

    static func summary(_ shelf: DatasetShelf, packs: [PackInfo], appearance: Appearance) -> String {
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

struct DatasetLinkRows: View {
    @Environment(\.appearance) private var appearance
    let shelf: DatasetShelf
    let id: String
    let link: DatasetLink

    var body: some View {
        FieldRow(label: appearance.text("settings.datasets.cadence")) {
            ChoiceButton(label: appearance.text((CadenceChoice(link.cadence) ?? .manual).key)) {
                DatasetLink.choices.map { option in
                    .row(MenuItem(id: option.rawValue, label: appearance.text(option.key),
                                  check: option.cadence == link.cadence ? appearance.text(SettingsKeys.menuCheck) : nil) {
                        shelf.setCadence(id, option.cadence)
                    })
                }
            }
        }
        FieldRow(label: appearance.text("settings.datasets.link.autoApply"), sub: appearance.text("settings.datasets.link.autoApply.sub"),
                 line: false) {
            ToggleSwitch(isOn: Binding(get: { link.autoApply }, set: { shelf.setAutoApply(id, $0) }), labelKey: "settings.datasets.link.autoApply")
        }
    }
}
