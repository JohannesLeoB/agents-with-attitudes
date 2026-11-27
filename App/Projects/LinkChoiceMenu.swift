import Chrome
import Project
import SwiftUI

@MainActor
enum LinkChoiceMenu {
    static func entries(_ choices: [LinkChoice], checked: String?, choose: @escaping @MainActor (LinkChoice) -> Void) -> [MenuEntry] {
        var entries: [MenuEntry] = []
        for place in choices.map(\.place).reduce(into: [String](), { if !$0.contains($1) { $0.append($1) } }) {
            if !place.isEmpty { entries.append(.head(id: "place." + place, label: Text(verbatim: place))) }
            entries += choices.filter { $0.place == place }.map { choice in
                .row(MenuItem(id: choice.id, label: Text(verbatim: choice.name), checked: checked == choice.id) { choose(choice) })
            }
        }
        return entries
    }
}
