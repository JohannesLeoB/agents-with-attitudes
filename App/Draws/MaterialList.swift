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
        VStack(alignment: .leading, spacing: 0) {
            SectionMark(label: appearance.text("draws.materials"), detail: draws.setup.name.isEmpty ? nil : Text(verbatim: draws.setup.name))
            ForEach(MaterialPart.allCases) { part in
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    appearance.text(part.key)
                        .designText(\.inkTertiary, size: Tokens.TextSize.small)
                        .lineLimit(1)
                        .frame(width: CGFloat(Tokens.Size.inspectorLabelWidth), alignment: .leading)
                    ChoiceButton(label: Text(verbatim: label(part)), entries: { entries(part) })
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if draws.material(part) != nil {
                        CertaintyDot(level: .likely, label: appearance.text(InspectorLane.certaintyKey(.likely)))
                    }
                }
                .frame(height: CGFloat(Tokens.Size.inspectorRowHeight))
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
