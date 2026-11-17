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
            .padding(.horizontal, Raster.listInset)
        ForEach(MaterialPart.allCases) { part in
            FieldRow(label: appearance.text(part.key)) {
                ChoiceButton(label: Text(verbatim: label(part)), truncation: .middle, entries: { entries(part) })
                    .opacity(draws.material(part) == nil ? Tokens.Opacity.disabled : 1)
            }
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
