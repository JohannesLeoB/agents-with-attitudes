import Chrome
import Design
import Draws
import Shell
import SwiftUI

struct MaterialList: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var adding: MaterialPart?
    @State private var newName = ""

    var body: some View {
        LaneSection(id: "draws.materials", title: appearance.string("draws.materials"), detail: draws.setup.name.isEmpty ? nil : Text(verbatim: draws.setup.name)) {
            ForEach(MaterialPart.allCases) { part in
                FieldRow(label: appearance.text(part.key)) {
                    ChoiceButton(label: Text(verbatim: label(part)), truncation: .middle, entries: { entries(part) })
                        .opacity(draws.material(part) == nil ? Tokens.Opacity.settled : 1)
                }
            }
        }
            .alert(appearance.text("draws.material.add"), isPresented: Binding(get: { adding != nil }, set: { if !$0 { adding = nil } })) {
                TextField(appearance.string("draws.own.name"), text: $newName)
                Button(appearance.string("draws.material.add.done")) {
                    draws.addMaterial(named: newName, for: adding)
                    adding = nil
                }
                Button(appearance.string("draws.own.cancel"), role: .cancel) { adding = nil }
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
        let chosen = part == .plinth && draws.plinthLikeFront ? nil : draws.current?.material(part)
        var entries: [MenuEntry] = []
        if part == .plinth {
            entries.append(.row(MenuItem(id: "likeFront", label: appearance.text("draws.material.likeFront"),
                                         checked: draws.plinthLikeFront) { draws.followFront() }))
        }
        entries.append(.row(MenuItem(id: "none", label: appearance.text("draws.material.none"),
                                     checked: chosen == nil && !(part == .plinth && draws.plinthLikeFront)) {
            draws.choose(part, material: nil)
        }))
        if !draws.materials.isEmpty { entries.append(.separator(id: "materials")) }
        entries += draws.materials.map { option in
            .row(MenuItem(id: option.id, label: Text(verbatim: option.name), meta: option.note.isEmpty ? nil : Text(verbatim: option.note),
                          checked: chosen == option.id) {
                draws.choose(part, material: option.id)
            })
        }
        entries.append(.separator(id: "material.new"))
        entries.append(.row(MenuItem(id: "material.add", label: appearance.text("draws.material.add")) {
            newName = ""
            adding = part
        }))
        return entries
    }
}
