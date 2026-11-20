import AppKit
import Design
import Shell
import SwiftUI

public struct HeadTool {
    let help: String
    let glyph: Icon
    let selected: Bool
    let label: Text?
    let tone: KeyPath<Colors, ColorValue>
    let anchor: AnchorBox?
    let action: () -> Void

    public init(help: String, glyph: Icon, selected: Bool = false, label: Text? = nil, tone: KeyPath<Colors, ColorValue> = \.inkTertiary,
                anchor: AnchorBox? = nil, action: @escaping () -> Void) {
        self.help = help
        self.glyph = glyph
        self.selected = selected
        self.label = label
        self.tone = tone
        self.anchor = anchor
        self.action = action
    }
}

public struct HeadToolButton: View {
    let tool: HeadTool

    public init(tool: HeadTool) {
        self.tool = tool
    }

    public var body: some View {
        Group {
            if tool.selected, let label = tool.label {
                TextButton(label: label, kind: .accent, pressed: false, action: tool.action) { Glyph(tool.glyph) }
            } else {
                SymbolButton(help: tool.help, glyph: tool.glyph, selected: tool.selected, tone: tool.tone, action: tool.action)
            }
        }
        .help(Text(verbatim: tool.help))
        .background {
            if let anchor = tool.anchor { AnchorMarker(box: anchor) }
        }
    }
}
