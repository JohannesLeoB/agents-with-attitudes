import AppKit
import Carbon.HIToolbox
import Design
import Shell
import SwiftUI

struct CommandStrip<Action: Equatable & Sendable, Slot: View>: View {
    @Environment(\.appearance) private var appearance
    let plan: CommandPlan<Action>
    let moreHelp: String
    let glyph: (Action) -> Icon?
    let help: (Action) -> String
    let label: (Action) -> Text?
    let shortcut: (Action) -> KeyboardShortcut?
    let perform: (Action, AnchorBox) -> Void
    let more: ([Action], AnchorBox) -> [MenuEntry]
    let pill: () -> Slot
    let foot: Bool

    var body: some View {
        HStack(spacing: Raster.gap) {
            group(plan.main)
            Spacer(minLength: 0)
            group(plan.end)
        }
        .environment(\.headTool, !foot)
        .padding(.leading, foot ? Raster.cornerInset : Raster.markEdge)
        .padding(.trailing, CGFloat(Tokens.Size.headPadRight))
        .frame(height: Raster.head)
        .frame(maxWidth: .infinity)
        .background(appearance.color(\.lane))
        .overlay(alignment: .top) { if foot { Hairline() } }
    }

    private func group(_ slots: [CommandSlot<Action>]) -> some View {
        HStack(spacing: Raster.gap) {
            ForEach(Array(slots.enumerated()), id: \.offset) { _, slot in
                view(slot)
            }
        }
    }

    @ViewBuilder
    private func view(_ slot: CommandSlot<Action>) -> some View {
        switch slot.kind {
        case .separator:
            Hairline(upright: true).frame(height: CGFloat(Tokens.Size.controlHeightSmall))
        case .pill:
            pill()
        case .more:
            Anchored { anchor in
                SymbolButton(help: moreHelp, glyph: .more, tone: \.inkSecondary, hover: .fill) {
                    anchor.showMenu(more(plan.overflow.compactMap(\.action), anchor))
                }
            }
        case .button:
            if let action = slot.action, let icon = glyph(action) {
                Anchored { anchor in
                    if let text = label(action), slot.cost > Tokens.Size.symbolSize {
                        TextButton(label: text, kind: .accent, disabled: slot.off) { perform(action, anchor) } glyph: { Glyph(icon) }
                            .keyboardShortcut(shortcut(action))
                    } else {
                        SymbolButton(help: help(action), glyph: icon, selected: slot.accent, disabled: slot.off,
                                     tone: slot.signal ? \.signal : \.inkSecondary, hoverTone: slot.signal ? \.signal : \.ink, hover: .fill) {
                            perform(action, anchor)
                        }
                        .keyboardShortcut(shortcut(action))
                    }
                }
            }
        }
    }
}

private struct Anchored<Content: View>: View {
    @State private var anchor = AnchorBox()
    @ViewBuilder let content: (AnchorBox) -> Content

    var body: some View {
        content(anchor).background(AnchorMarker(box: anchor))
    }
}

extension Raster {
    /// What a lane of this width leaves for its command head or foot between the strip's edges.
    public static func commandRoom(_ width: Double, foot: Bool = false) -> Double {
        width - Double(foot ? cornerInset : markEdge) - Tokens.Size.headPadRight
    }
}
