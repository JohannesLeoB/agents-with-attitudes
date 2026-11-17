import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct MaterialList: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        SectionHead(text: appearance.text("draws.materials"), detail: draws.setup.name.isEmpty ? nil : Text(verbatim: draws.setup.name))
        ForEach(MaterialPart.allCases) { part in
            MaterialRow(name: appearance.text(part.key), value: label(part), chosen: draws.material(part) != nil) { entries(part) }
        }
    }

    private func label(_ part: MaterialPart) -> String {
        let chosen = draws.material(part)?.name
        if part == .plinth, draws.plinthLikeFront {
            return chosen.map { appearance.format("draws.material.likeFront.named", $0) } ?? appearance.string("draws.material.likeFront")
        }
        return chosen ?? appearance.string("draws.material.none")
    }

    private func entries(_ part: MaterialPart) -> [MenuEntry] {
        let check = appearance.text(SettingsKeys.menuCheck)
        let chosen = part == .plinth && draws.plinthLikeFront ? nil : draws.current?.material(part)
        var entries: [MenuEntry] = []
        if part == .plinth {
            entries.append(.row(MenuItem(id: "likeFront", label: appearance.text("draws.material.likeFront"),
                                         check: draws.plinthLikeFront ? check : nil) { draws.followFront() }))
        }
        entries.append(.row(MenuItem(id: "none", label: appearance.text("draws.material.none"),
                                     check: chosen == nil && !(part == .plinth && draws.plinthLikeFront) ? check : nil) {
            draws.choose(part, material: nil)
        }))
        if !draws.setup.materials.isEmpty { entries.append(.separator(id: "materials")) }
        entries += draws.setup.materials.map { option in
            .row(MenuItem(id: option.id, label: Text(verbatim: option.name), meta: option.note.isEmpty ? nil : Text(verbatim: option.note),
                          check: chosen == option.id ? check : nil) {
                draws.choose(part, material: option.id)
            })
        }
        return entries
    }
}

struct MaterialRow: View {
    @Environment(\.appearance) private var appearance
    let name: Text
    let value: String
    let chosen: Bool
    let entries: () -> [MenuEntry]
    @State private var anchor = AnchorBox()

    var body: some View {
        LaneRow(path: Icon.tag.path, label: name, selected: false, menu: entries, action: { anchor.showMenu(entries()) }) {
            Text(verbatim: value)
                .designText(chosen ? \.inkSecondary : \.inkTertiary, size: Tokens.TextSize.small)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(Text(verbatim: value))
        }
        .background(AnchorMarker(box: anchor))
        .accessibilityValue(Text(verbatim: value))
    }
}
