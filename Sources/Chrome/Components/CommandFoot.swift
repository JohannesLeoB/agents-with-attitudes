import AppKit
import Carbon.HIToolbox
import Design
import Shell
import SwiftUI

public struct CommandFoot<Action: Equatable & Sendable, Slot: View>: View {
    let strip: CommandStrip<Action, Slot>

    public init(plan: CommandPlan<Action>, moreHelp: String, glyph: @escaping (Action) -> Icon?, help: @escaping (Action) -> String,
                label: @escaping (Action) -> Text? = { _ in nil }, shortcut: @escaping (Action) -> KeyboardShortcut? = { _ in nil },
                perform: @escaping (Action, AnchorBox) -> Void, more: @escaping ([Action], AnchorBox) -> [MenuEntry],
                @ViewBuilder pill: @escaping () -> Slot) {
        strip = CommandStrip(plan: plan, moreHelp: moreHelp, glyph: glyph, help: help, label: label, shortcut: shortcut, perform: perform,
                             more: more, pill: pill, foot: true)
    }

    public var body: some View { strip }
}

extension CommandFoot where Slot == EmptyView {
    public init(plan: CommandPlan<Action>, moreHelp: String, glyph: @escaping (Action) -> Icon?, help: @escaping (Action) -> String,
                label: @escaping (Action) -> Text? = { _ in nil }, shortcut: @escaping (Action) -> KeyboardShortcut? = { _ in nil },
                perform: @escaping (Action, AnchorBox) -> Void, more: @escaping ([Action], AnchorBox) -> [MenuEntry]) {
        self.init(plan: plan, moreHelp: moreHelp, glyph: glyph, help: help, label: label, shortcut: shortcut, perform: perform, more: more) {
            EmptyView()
        }
    }
}
