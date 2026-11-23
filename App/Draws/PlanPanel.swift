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
        LaneSection(id: "draws.plan.template", title: appearance.string("draws.plan.template"), detail: sheet.name.isEmpty ? nil : Text(verbatim: sheet.name)) {
            fact("draws.plan.format", sheet.format)
            fact("draws.plan.scaleLabel", draws.planScale.map { PlanEngine.scaleLabel($0) } ?? draws.packs.template?.noScale ?? "")
            fact("draws.plan.fields", Format.number(sheet.fields.count))
        }
        LaneSection(id: "draws.plan.filing", title: appearance.string("draws.plan.filing")) {
            if let rolePath = draws.rolePath {
                BlockNote(text: Text(verbatim: rolePath))
            } else {
                BlockNotice(kind: .warning, title: appearance.text("draws.plan.noRole")) {
                    TextButton(label: appearance.text("draws.plan.noRole.fix"), size: .compact, pressed: false) { draws.openFolderScheme() }
                }
            }
        }
    }

    private func fact(_ key: String, _ value: String) -> some View {
        FieldRow(label: appearance.text(key)) {
            ValueText(text: Text(verbatim: value), tone: \.ink)
                .monospacedDigit()
        }
    }

}

/// Two variants side by side: which one to compare with and what changed per zone.
struct ComparePanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        compare
    }

    private var compare: some View {
        LaneSection(id: "draws.compare", title: appearance.string("draws.compare")) {
        if let other = draws.compared, let current = draws.current {
            FieldRow(label: appearance.text("draws.compare.with")) {
                ChoiceButton(label: Text(verbatim: appearance.format("draws.compare.pair", other.letter, current.letter)), entries: {
                    return draws.others.map { variant in
                        .row(MenuItem(id: variant.id, label: Text(verbatim: DrawsText.variant(variant.letter, appearance)),
                                      meta: appearance.text(variant.stage.key), checked: variant.id == other.id) {
                            draws.compare(with: variant.id)
                        })
                    }
                })
            }
            let changes = draws.changes.sorted { $0.key < $1.key }
            if changes.isEmpty {
                BlockNote(text: appearance.text("draws.compare.same"))
            }
            ForEach(changes, id: \.key) { index, change in
                let zones = draws.zones.indices.contains(index) ? draws.zones : other.zones
                let name = zones.indices.contains(index) ? DrawsText.zone(zones[index], at: index, appearance) : ""
                FieldRow(label: Text(verbatim: DrawsText.change(change, zone: name, appearance))) { EmptyView() }
            }
        } else {
            BlockNote(text: appearance.text("draws.compare.none"))
        }
        }
    }
}
