import AppKit
import Carbon.HIToolbox
import Design
import Shell
import SwiftUI

public struct CommandHead<Action: Equatable & Sendable, Slot: View>: View {
    let strip: CommandStrip<Action, Slot>

    public init(plan: CommandPlan<Action>, moreHelp: String, glyph: @escaping (Action) -> Icon?, help: @escaping (Action) -> String,
                shortcut: @escaping (Action) -> KeyboardShortcut? = { _ in nil }, perform: @escaping (Action) -> Void,
                more: @escaping ([Action]) -> [MenuEntry], @ViewBuilder pill: @escaping () -> Slot) {
        strip = CommandStrip(plan: plan, moreHelp: moreHelp, glyph: glyph, help: help, label: { _ in nil }, shortcut: shortcut,
                             perform: { action, _ in perform(action) }, more: { actions, _ in more(actions) }, pill: pill, foot: false)
    }

    public var body: some View { strip }
}
