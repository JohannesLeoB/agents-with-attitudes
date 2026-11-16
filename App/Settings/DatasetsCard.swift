import Chrome
import Design
import Stash
import SwiftUI

struct DatasetsCard: View {
    @Environment(\.appearance) private var appearance
    let shelf: StashShelf?
    @State private var sourceURLs: [URL]?

    var body: some View {
        VStack(spacing: 0) {
            if let shelf {
                ForEach(shelf.datasets) { dataset in
                    DatasetLine(shelf: shelf, dataset: dataset, current: dataset.id == shelf.currentID,
                                first: dataset.id == StashDataset.first.id)
                }
                HStack {
                    Spacer(minLength: 0)
                    TextButton(label: appearance.text("settings.datasets.fromSource"), kind: .neutral) { sourceURLs = SourceSetupView.pick() }
                    TextButton(label: appearance.text("settings.datasets.add"), kind: .neutral) { shelf.create() }
                }
                .sheet(isPresented: Binding(get: { sourceURLs != nil }, set: { if !$0 { sourceURLs = nil } })) {
                    SourceSetupView(shelf: shelf, urls: sourceURLs ?? []) { sourceURLs = nil }
                }
                .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                .padding(.vertical, CGFloat(Tokens.Spacing.step12))
            } else {
                BlockNote(text: appearance.text("settings.datasets.none"))
            }
        }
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
        SettingsRow(label: Text(verbatim: dataset.mark),
                    sub: current ? appearance.text("settings.datasets.current") : nil) {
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
        .onAppear { draft = dataset.name }
        .onChange(of: dataset.name) { _, name in draft = name }
    }
}
