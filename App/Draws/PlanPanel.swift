import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct PlanPanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        @Bindable var draws = draws
        let sheet = draws.setup.sheet
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            SectionMark(label: appearance.text("draws.plan.mode"))
            SegmentedControl(options: PlanMode.allCases.map { SegmentOption(id: $0, label: appearance.text($0.key)) }, selection: $draws.planMode)
            SectionMark(label: appearance.text("draws.plan.template"),
                        detail: sheet.name.isEmpty ? nil : Text(verbatim: sheet.name))
            FactGrid(items: [
                FactGridItem(id: "format", label: appearance.text("draws.plan.format"), value: Text(verbatim: sheet.format)),
                FactGridItem(id: "scale", label: appearance.text("draws.plan.scaleLabel"),
                             value: Text(verbatim: draws.planScale.map { PlanEngine.scaleLabel($0) } ?? (sheet.drawable ? appearance.string("draws.plan.tooLarge") : ""))),
                FactGridItem(id: "fields", label: appearance.text("draws.plan.fields"), value: Text(verbatim: Format.number(sheet.fields.count))),
            ])
            if draws.planMode == .compare {
                compare
            }
            SectionMark(label: appearance.text("draws.plan.filing"))
            Text(verbatim: draws.rolePath ?? appearance.string("draws.plan.noRole"))
                .designText(draws.rolePath == nil ? \.inkTertiary : \.inkSecondary, size: Tokens.TextSize.small)
                .lineLimit(1)
                .truncationMode(.middle)
            TextButton(label: appearance.text("draws.compile.pdf"), kind: .accent, disabled: !draws.canFile || draws.planScale == nil, action: file) {
                Glyph(.doc)
            }
            .help(appearance.text(draws.canFile ? "draws.compile.pdf" : "draws.compile.noProject"))
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step20))
        .padding(.bottom, CGFloat(Tokens.Spacing.step12))
    }

    @ViewBuilder
    private var compare: some View {
        SectionMark(label: appearance.text("draws.compare"))
        if let other = draws.compared, let current = draws.current {
            ChoiceButton(label: Text(verbatim: appearance.format("draws.compare.pair", other.letter, current.letter)), entries: {
                let check = appearance.text(SettingsKeys.menuCheck)
                return draws.others.map { edition in
                    .row(MenuItem(id: edition.id, label: Text(verbatim: appearance.format("draws.edition.name", edition.letter)),
                                  meta: appearance.text(edition.stage.key), check: edition.id == other.id ? check : nil) {
                        draws.compare(with: edition.id)
                    })
                }
            })
            let changes = draws.changes.sorted { $0.key < $1.key }
            if changes.isEmpty {
                appearance.text("draws.compare.same")
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
            }
            ForEach(changes, id: \.key) { index, change in
                let zones = draws.zones.indices.contains(index) ? draws.zones : other.zones
                let name = zones.indices.contains(index) ? DrawsText.zone(zones[index], at: index, appearance) : ""
                Text(verbatim: DrawsText.change(change, zone: name, appearance))
                    .designText(\.ink, size: Tokens.TextSize.small)
                    .lineLimit(2)
            }
        } else {
            appearance.text("draws.compare.none")
                .designText(\.inkTertiary, size: Tokens.TextSize.small)
        }
    }

    private func file() {
        guard let edition = draws.current, let url = PlanExport.render(draws) else { return }
        Task { await draws.file(url, of: edition) }
    }
}
