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
    let mail: (String, String, URL?) -> Bool
    let canMail: () -> Bool

    var body: some View {
        VStack(spacing: 0) {
            head
            DotCanvas {
                switch draws.editor {
                case .configurator: ConfiguratorCanvas(draws: draws)
                case .plan: PlanCanvas(draws: draws)
                case .draw, .board, .render:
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
            if draws.editor == .configurator {
                HStack(spacing: CGFloat(Tokens.Spacing.step2)) {
                    ForEach(CanvasMode.allCases) { tool in
                        SymbolButton(help: appearance.string(tool.key), glyph: DrawsIcon.tool(tool), selected: draws.tool == tool,
                                     tone: \.inkSecondary, ringed: false, hover: .fill) {
                            draws.tool = tool
                        }
                    }
                }
                divider
                TextButton(label: appearance.text("draws.underlay"), kind: .plain, size: .compact, pressed: false,
                           plate: draws.underlay ? \.selection : nil) {
                    draws.underlay.toggle()
                }
                .accessibilityAddTraits(draws.underlay ? .isSelected : [])
            }
            if draws.editor == .plan {
                HStack(spacing: CGFloat(Tokens.Spacing.step2)) {
                    ForEach(PlanMode.allCases) { mode in
                        SymbolButton(help: appearance.string(mode.key), glyph: DrawsIcon.mode(mode), selected: draws.planMode == mode,
                                     tone: \.inkSecondary, ringed: false, hover: .fill) {
                            draws.planMode = mode
                        }
                    }
                }
            }
            if draws.editor.live {
                divider
                ChoiceButton(label: appearance.text("draws.compile"), entries: { compileEntries })
            }
            Text(verbatim: appearance.format("draws.zoom", Format.number(DrawsState.zoomPercent)))
                .designText(\.inkTertiary, size: Tokens.TextSize.small)
                .monospacedDigit()
                .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            LaneTools(desk: desk, lane: .center, name: name)
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(appearance.color(\.line))
            .frame(width: CGFloat(Tokens.Size.hairline), height: CGFloat(Tokens.Spacing.step16))
            .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
    }

    private var compileEntries: [MenuEntry] {
        [
            .row(MenuItem(id: "plan.pdf", label: appearance.text("draws.compile.pdf"),
                          meta: draws.canFile ? nil : appearance.text("draws.compile.noProject")) { filePlan() }),
            .row(MenuItem(id: "plan.mail", label: appearance.text("draws.compile.mail"),
                          meta: canMail() ? nil : appearance.text("draws.mail.none")) { mailPlan() }),
        ]
    }

    private func filePlan() {
        guard draws.canFile, let url = PlanExport.render(draws) else { return }
        Task { await draws.file(url) }
    }

    private func mailPlan() {
        guard canMail(), let edition = draws.current else { return }
        let url = PlanExport.render(draws)
        let text = DrawsText.mail(draws, edition, file: url?.lastPathComponent, appearance)
        Task {
            if let url, draws.canFile { await draws.file(url) }
            _ = mail(text.subject, text.body, url)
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
            if let filed = draws.filed {
                let note = appearance.format("draws.compile.filed", filed)
                Text(verbatim: note)
                    .designText(\.inkSecondary, size: Tokens.TextSize.small)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(Text(verbatim: note))
            }
            StageChip(label: appearance.text(draws.stage.key))
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
        .frame(height: CGFloat(Tokens.Size.footerHeight))
    }
}
