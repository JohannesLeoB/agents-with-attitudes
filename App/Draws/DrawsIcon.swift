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
        case .board: .board
        case .render: .render
        }
    }

    static func mode(_ mode: PlanMode) -> Icon {
        switch mode {
        case .sheet: .plan
        case .compare: .compare
        }
    }

    static func tool(_ tool: CanvasMode) -> Icon {
        switch tool {
        case .select: .select
        case .line: .line
        case .measure: .measure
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
        }
    }
}
