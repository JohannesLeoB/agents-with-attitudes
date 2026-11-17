import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct CanvasLane: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let desk: DeskState

    var body: some View {
        VStack(spacing: 0) {
            head
            DotCanvas {
                if draws.editor == .configurator {
                    ConfiguratorCanvas(draws: draws)
                } else {
                    Text(verbatim: appearance.format("draws.canvas.empty", appearance.string(draws.editor.key)))
                        .designText(\.inkTertiary, size: Tokens.TextSize.body)
                }
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var head: some View {
        let name = appearance.string(draws.editor.key)
        return LaneHead(lane: .center) {
            HeaderTitle(text: Text(verbatim: name))
            Text(verbatim: appearance.string(draws.editor.subtitleKey))
                .designText(\.inkTertiary, size: Tokens.TextSize.small)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 0)
            HStack(spacing: CGFloat(Tokens.Spacing.step2)) {
                ForEach(CanvasMode.allCases) { tool in
                    SymbolButton(help: appearance.string(tool.key), glyph: DrawsIcon.tool(tool), selected: draws.tool == tool,
                                 tone: \.inkSecondary, ringed: false, hover: .fill) {
                        draws.tool = tool
                    }
                }
            }
            Rectangle()
                .fill(appearance.color(\.line))
                .frame(width: CGFloat(Tokens.Size.hairline), height: CGFloat(Tokens.Spacing.step16))
                .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
            TextButton(label: appearance.text("draws.underlay"), kind: .plain, size: .compact, pressed: false,
                       plate: draws.underlay ? \.selection : nil) {
                draws.underlay.toggle()
            }
            .accessibilityAddTraits(draws.underlay ? .isSelected : [])
            Text(verbatim: appearance.format("draws.zoom", Format.number(DrawsState.zoomPercent)))
                .designText(\.inkTertiary, size: Tokens.TextSize.small)
                .monospacedDigit()
                .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            DrawsHeadTools(desk: desk, lane: .center, name: name)
        }
    }

    private var footer: some View {
        let crumb = appearance.format("draws.crumb", DrawsText.project(draws, appearance), draws.current?.letter ?? "",
                                      appearance.string(draws.editor.key))
        return HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Text(verbatim: crumb)
                .designText(\.inkTertiary, size: Tokens.TextSize.small)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(Text(verbatim: crumb))
            Spacer(minLength: 0)
            StageChip(label: appearance.text(draws.stage.key))
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
        .frame(height: CGFloat(Tokens.Size.footerHeight))
    }
}
