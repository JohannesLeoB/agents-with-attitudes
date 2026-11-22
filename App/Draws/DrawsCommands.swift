import Design
import Draws
import SwiftUI

/// Draws in the menu bar: zoom and turn of the surface on show, where every Mac app keeps them.
struct DrawsCommands: Commands {
    let session: AppSession?
    @FocusedValue(\.openArea) private var focusedArea

    private var pane: DrawsPane? {
        guard let session else { return nil }
        return session.panes[focusedArea ?? session.desk.currentID] as? DrawsPane
    }

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            if let pane {
                let desk = pane.surfaces.desk(pane.draws)
                CommandItem(titleKey: "draws.menu.zoomIn", shortcut: KeyboardShortcut("+", modifiers: .command), enabled: desk != nil) {
                    desk?.zoom(by: Tokens.Scale.drawingButton)
                }
                CommandItem(titleKey: "draws.menu.zoomOut", shortcut: KeyboardShortcut("-", modifiers: .command), enabled: desk != nil) {
                    desk?.zoom(by: 1 / Tokens.Scale.drawingButton)
                }
                CommandItem(titleKey: "draws.menu.fit", shortcut: KeyboardShortcut("0", modifiers: .command), enabled: desk != nil) { desk?.fitContent() }
                if pane.draws.editor == .board {
                    CommandItem(titleKey: "draws.board.zoom.all", shortcut: KeyboardShortcut("0", modifiers: [.command, .option]), enabled: desk != nil) {
                        desk?.fitAll()
                    }
                }
                CommandItem(titleKey: "draws.board.zoom.actual", shortcut: KeyboardShortcut("1", modifiers: .command), enabled: desk != nil) {
                    desk?.actualSize()
                }
                if pane.draws.editor != .plan {
                    CommandItem(titleKey: "draws.view.turn", shortcut: nil, enabled: desk != nil) { desk?.turn(by: .pi / 2) }
                    CommandItem(titleKey: "draws.view.straighten", shortcut: nil, enabled: desk != nil) { desk?.straighten() }
                }
                Divider()
            }
        }
    }
}
