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
        let sheet = draws.setup.sheet
        if draws.comparing {
            compare
        }
        SectionHead(text: appearance.text("draws.plan.template"), detail: sheet.name.isEmpty ? nil : Text(verbatim: sheet.name))
            .padding(.horizontal, Raster.listInset)
        fact("draws.plan.format", sheet.format)
        fact("draws.plan.scaleLabel", draws.planScale.map { PlanEngine.scaleLabel($0) } ?? (sheet.drawable ? appearance.string("draws.plan.tooLarge") : ""))
        fact("draws.plan.fields", Format.number(sheet.fields.count))
        SectionHead(text: appearance.text("draws.plan.filing"))
            .padding(.horizontal, Raster.listInset)
        FieldRow(label: Text(verbatim: draws.rolePath ?? appearance.string("draws.plan.noRole")), line: false) { EmptyView() }
            .opacity(draws.rolePath == nil ? Tokens.Opacity.disabled : 1)
    }

    private func fact(_ key: String, _ value: String) -> some View {
        FieldRow(label: appearance.text(key)) {
            Text(verbatim: value)
                .designText(\.ink, size: Tokens.TextSize.body)
                .monospacedDigit()
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }

    @ViewBuilder
    private var compare: some View {
        SectionHead(text: appearance.text("draws.compare"))
            .padding(.horizontal, Raster.listInset)
        if let other = draws.compared, let current = draws.current {
            FieldRow(label: appearance.text("draws.compare.with")) {
                ChoiceButton(label: Text(verbatim: appearance.format("draws.compare.pair", other.letter, current.letter)), entries: {
                    let check = appearance.text(SettingsKeys.menuCheck)
                    return draws.others.map { variant in
                        .row(MenuItem(id: variant.id, label: Text(verbatim: DrawsText.variant(variant.letter, appearance)),
                                      meta: appearance.text(variant.stage.key), check: variant.id == other.id ? check : nil) {
                            draws.compare(with: variant.id)
                        })
                    }
                })
            }
            let changes = draws.changes.sorted { $0.key < $1.key }
            if changes.isEmpty {
                FieldRow(label: appearance.text("draws.compare.same"), line: false) { EmptyView() }
            }
            ForEach(changes, id: \.key) { index, change in
                let zones = draws.zones.indices.contains(index) ? draws.zones : other.zones
                let name = zones.indices.contains(index) ? DrawsText.zone(zones[index], at: index, appearance) : ""
                FieldRow(label: Text(verbatim: DrawsText.change(change, zone: name, appearance))) { EmptyView() }
            }
        } else {
            FieldRow(label: appearance.text("draws.compare.none"), line: false) { EmptyView() }
        }
    }
}
