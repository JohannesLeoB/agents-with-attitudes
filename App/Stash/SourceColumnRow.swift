import Chrome
import Design
import Stash
import SwiftUI

struct SourceColumnRow: View {
    @Environment(\.appearance) private var appearance
    let column: SourceColumn
    let pick: (SourceRole) -> Void

    var body: some View {
        FieldRow(label: Text(verbatim: column.name),
                 sub: column.samples.isEmpty ? nil : Text(verbatim: column.samples.joined(separator: " \u{00B7} "))) {
            CertaintyDot(level: level, label: appearance.text(column.certainty.key))
            ChoiceButton(label: appearance.text(column.role.key)) { entries }
        }
    }

    private var level: CertaintyDot.Level {
        switch column.certainty {
        case .sure: .sure
        case .likely: .likely
        case .guess: .guess
        }
    }

    private var entries: [MenuEntry] {
        SourceRoleGroup.allCases.flatMap { group -> [MenuEntry] in
            let head = MenuEntry.head(id: group.key, label: appearance.text(group.key))
            let rows = group.roles.map { role in
                MenuEntry.row(MenuItem(id: role.rawValue, label: appearance.text(role.key),
                                       check: role == column.role ? appearance.text("lane.check") : nil) { pick(role) })
            }
            return [head] + rows
        }
    }
}
