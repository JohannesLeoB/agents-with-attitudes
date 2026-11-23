import Chrome
import Design
import Draws
import Shell
import SwiftUI

enum DrawsIcon {
    static func editor(_ kind: EditorKind) -> Icon {
        switch kind {
        case .draw: .sketch
        case .configurator: .configurator
        case .plan: .plan
        case .compare: .compare
        case .board: .board
        case .render: .render
        case .files: .folder
        }
    }

    static func tool(_ tool: CanvasMode) -> Icon {
        switch tool {
        case .select: .select
        case .pen: .pen
        case .eraser: .eraser
        case .line: .line
        case .measure: .measure
        case .calibrate: .calibrate
        case .symbol: .symbol
        case .text: .text
        }
    }

    static func tone(_ tone: LayerTone, _ appearance: Appearance) -> Color {
        switch tone {
        case .ink: appearance.color(\.ink)
        case .inkSecondary: appearance.color(\.inkSecondary)
        case .inkTertiary: appearance.color(\.inkTertiary)
        case .coral: appearance.mood(\.coral)
        case .apricot: appearance.mood(\.apricot)
        case .rose: appearance.mood(\.rose)
        case .older: appearance.color(\.sheetOlder)
        case .newer: appearance.color(\.sheetNewer)
        }
    }
}
