import AppKit
import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

/// Right lane, last: what goes out of the editor, as a preview, a PDF or a mail.
struct OutputBlock: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let mail: (String, String, URL?) -> MailDraftResult
    let canMail: () -> Bool
    @State private var anchor = AnchorBox()
    @State private var preview: (url: URL, output: () -> Void)?
    @State private var answered = false

    var body: some View {
        if let entries {
            BlockHead(key: "draws.compile")
            FieldRow(label: appearance.text(answered ? "draws.compile.done" : "draws.compile.what"), line: false) {
                ChoiceButton(label: appearance.text("draws.compile.choose"), entries: entries, anchor: anchor)
            }
            .onChange(of: draws.filedNote) { _, note in if note != nil { answer() } }
            .sheet(unwrapping: $preview) { shown in
                PrintPreview(url: shown.url, close: { preview = nil }, output: shown.output)
            }
        }
    }

    private var entries: (() -> [MenuEntry])? {
        switch draws.editor {
        case .configurator, .plan: { planEntries }
        case .board where draws.editingMaster == nil: { boardEntries }
        default: nil
        }
    }

    /// The output answers with a word for a moment after something went out.
    private func answer() {
        withAnimation(appearance.ease(Tokens.Duration.bloom, Tokens.Easing.bloom)) { answered = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Tokens.Duration.answer))
            withAnimation(appearance.ease(Tokens.Duration.bloom)) { answered = false }
        }
    }

    private var boardEntries: [MenuEntry] {
        [
            .row(MenuItem(id: "board.preview", label: appearance.text("draws.preview")) {
                Task {
                    let company = draws.company()
                    guard let url = await BoardExport.preview(draws, company: company) else { return }
                    preview = (url, { Task { if await BoardExport.file(draws, company: company) { answer() } } })
                }
            }),
            .row(MenuItem(id: "board.pdf", label: appearance.text("draws.board.export")) {
                Task { if await BoardExport.file(draws, company: draws.company()) { answer() } }
            }),
        ]
    }

    private var planEntries: [MenuEntry] {
        let missing = draws.planGap.map { appearance.text($0.key) }
        return [
            .row(MenuItem(id: "plan.preview", label: appearance.text("draws.preview"), meta: missing) {
                guard let url = PlanExport.render(draws) else { return draws.fail(.plan(draws.planGap?.key ?? PlanExport.unrendered)) }
                preview = (url, { PlanExport.file(draws) })
            }),
            .row(MenuItem(id: "plan.pdf", label: appearance.text("draws.compile.pdf"),
                          meta: draws.filing ? appearance.text("draws.compile.filing")
                              : PlanExport.blocked(draws).map { appearance.text($0.key) } ?? missing) { PlanExport.file(draws) }),
            .row(MenuItem(id: "plan.mail", label: appearance.text("draws.compile.mail"),
                          meta: canMail() ? missing : appearance.text("draws.mail.none")) { mailPlan() }),
        ]
    }

    private func mailPlan() {
        guard canMail() else { return draws.fail(.plan("draws.mail.none")) }
        guard let variant = draws.current else { return draws.fail(.plan(PlanGap.noZone.key)) }
        if draws.filedFile == nil, let gap = draws.planGap { return draws.fail(.plan(gap.key)) }
        let filed = draws.filedFile
        let rendered = filed == nil ? PlanExport.render(draws) : nil
        guard filed != nil || rendered != nil else { return draws.fail(.plan(PlanExport.unrendered)) }
        Task {
            var attached = filed ?? rendered
            if let rendered, draws.canFile, let placed = await draws.file(rendered, of: variant) { attached = placed }
            let text = DrawsText.mail(draws, variant, file: attached?.lastPathComponent, appearance)
            switch mail(text.subject, text.body, attached) {
            case .drafted: break
            case .unreadable: draws.fail(.plan("draws.failure.unmailed"))
            case .noAccount: draws.fail(.plan("draws.mail.none"))
            }
        }
    }
}
