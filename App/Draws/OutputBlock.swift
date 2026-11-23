import AppKit
import Chrome
import Core
import Design
import Draws
import Project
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
            if draws.editor == .configurator || draws.editor == .plan {
                stage
            }
            FieldRow(label: answered ? appearance.text("draws.compile.done") : Text(verbatim: offered), line: false) {
                ChoiceButton(label: appearance.text("draws.compile.choose"), entries: entries, anchor: anchor)
            }
            .onChange(of: draws.filedNote) { _, note in if note != nil { answer() } }
            .sheet(unwrapping: $preview) { shown in
                PrintPreview(url: shown.url, close: { preview = nil }, output: shown.output)
            }
        }
    }

    /// The stage printed in the plan head, set where the plan goes out.
    private var stage: some View {
        @Bindable var draws = draws
        return FieldRow(label: appearance.text("draws.stage")) {
            SegmentedControl(options: Stage.allCases.map { SegmentOption(id: $0, label: appearance.text($0.key)) }, selection: $draws.stage)
                .fixedSize()
        }
    }

    /// What the menu really holds, named in the row: a PDF only where the editor makes one, a project only where projects are linked.
    private var offered: String {
        var parts: [String] = []
        switch draws.editor {
        case .configurator, .plan: parts.append(appearance.string("draws.compile.offer.pdf"))
        case .board where draws.editingMaster == nil: parts.append(appearance.string("draws.compile.offer.pdf"))
        default: break
        }
        parts.append(appearance.string("draws.compile.offer.variant"))
        if draws.linksProjects() { parts.append(appearance.string("draws.compile.offer.project")) }
        return Format.join(parts, separator: ", ")
    }

    private var entries: (() -> [MenuEntry])? {
        guard draws.editor != .files, draws.current != nil else { return nil }
        return {
            var entries: [MenuEntry] = switch draws.editor {
            case .configurator, .plan: planEntries
            case .board where draws.editingMaster == nil: boardEntries
            default: []
            }
            if !entries.isEmpty { entries.append(.separator(id: "out.work")) }
            return entries + workEntries
        }
    }

    /// A copy as a new variant, and the variant added to a project: outputs like saving, nothing that has to be chosen before.
    private var workEntries: [MenuEntry] {
        var entries: [MenuEntry] = []
        if let current = draws.current {
            entries.append(.row(MenuItem(id: "variant.clone", label: Text(verbatim: appearance.format("draws.variant.clone", current.letter))) {
                draws.clone(current.id)
            }))
        }
        entries.append(.row(MenuItem(id: "variant.new", label: appearance.text("draws.variant.new")) { draws.add() }))
        guard draws.linksProjects() else { return entries }
        entries.append(.separator(id: "out.project"))
        entries.append(.head(id: "project.head", label: appearance.text("draws.project.add")))
        entries += draws.recentProjects.filter { $0.id != draws.projectID }.map { project in
            .row(MenuItem(id: "project." + project.id, label: Text(verbatim: project.title),
                          meta: project.number.isEmpty ? nil : Text(verbatim: project.number)) { draws.addCurrent(toProject: project.id) })
        }
        entries.append(.row(MenuItem(id: "project.search", label: appearance.text("draws.project.search")) { draws.searchingProjects = true }))
        entries.append(.row(MenuItem(id: "project.folder", label: appearance.text("draws.project.folder")) { chooseFolder() }))
        return entries
    }

    private func chooseFolder() {
        guard let url = FilePick.folder(prompt: appearance.string("draws.project.choose")) else { return }
        let name = url.standardizedFileURL.lastPathComponent
        guard let project = draws.projects.projects.first(where: { $0.id == name || $0.id.hasSuffix(FolderSchemeEngine.separator + name) }) else {
            draws.unknownFolder = true
            draws.searchingProjects = true
            return
        }
        draws.addCurrent(toProject: project.id)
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
                          meta: draws.filing ? appearance.text("draws.compile.filing") : missing) { PlanExport.file(draws) }),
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
