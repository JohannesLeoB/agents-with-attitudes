import AppKit
import Chrome
import Core
import Draws
import Shell
import SwiftUI

@MainActor
enum CabinetMenu {
    static func show(_ draws: DrawsState, at index: Int, point: NSPoint, appearance: Appearance, edit: (() -> Void)? = nil) {
        guard draws.segments.indices.contains(index) else { return }
        draws.selectSegment(index)
        let check = appearance.text(SettingsKeys.menuCheck)
        let open = { (entries: [MenuEntry]) in
            _ = MenuPanel.shared.show(entries: entries, anchor: .point(point), window: NSApp.keyWindow)
        }
        var entries: [MenuEntry] = [
            .row(MenuItem(id: "cabinet.type", label: appearance.text("draws.field.type"), meta: Text(verbatim: DrawsText.type(draws, at: index))) {
                open(types(draws, at: index, check: check))
            }),
            .row(MenuItem(id: "cabinet.split", label: appearance.text("draws.field.split"),
                          meta: Text(verbatim: DrawsText.split(draws, at: index, appearance))) {
                open(splits(draws, at: index, check: check, appearance: appearance))
            }),
        ]
        if let hinge = draws.hinge(at: index) {
            entries += [HingeSide.left, HingeSide.right].map { side in
                .row(MenuItem(id: "cabinet.hinge." + side.rawValue, label: Text(verbatim: appearance.format("draws.menu.hinge", DrawsText.hinge(side, appearance))),
                              check: hinge == side ? check : nil) { draws.setHinge(side, at: index) })
            }
        }
        entries.append(.separator(id: "cabinet.place"))
        if let edit {
            entries.append(.row(MenuItem(id: "cabinet.width", label: appearance.text("draws.menu.width"), action: edit)))
        }
        entries += [
            .row(MenuItem(id: "cabinet.before", label: appearance.text("draws.menu.insertLeft")) { draws.insertCabinet(beside: index, after: false) }),
            .row(MenuItem(id: "cabinet.after", label: appearance.text("draws.menu.insertRight")) { draws.insertCabinet(beside: index, after: true) }),
            .row(MenuItem(id: "cabinet.duplicate", label: appearance.text("draws.menu.duplicate")) { draws.duplicateSegment(at: index) }),
            .separator(id: "cabinet.end"),
            .row(MenuItem(id: "cabinet.reset", label: appearance.text("draws.menu.reset")) { draws.resetCabinet(at: index) }),
            .row(MenuItem(id: "cabinet.remove", label: appearance.text("draws.menu.remove"), danger: true) { draws.removeSegment(at: index) }),
        ]
        open(entries)
    }

    static func types(_ draws: DrawsState, at index: Int, check: Text) -> [MenuEntry] {
        let now = draws.cabinet(at: index)?.kind
        return DrawsText.kinds(draws).map { kind, name in
            .row(MenuItem(id: "type." + kind.rawValue, label: Text(verbatim: name), check: now == kind ? check : nil) { draws.setType(kind, at: index) })
        }
    }

    static func splits(_ draws: DrawsState, at index: Int, check: Text, appearance: Appearance) -> [MenuEntry] {
        guard let pack = draws.packs.kitchen else { return [] }
        let now = draws.zone?.override(at: index).division
        return PlanEngine.splits(pack).map { split in
            .row(MenuItem(id: "split." + split.name, label: Text(verbatim: DrawsText.split(split, pack: pack, appearance)),
                          check: now == split ? check : nil) {
                draws.setSplit(split, at: index)
            })
        }
    }
}
