import AppKit
import Assistant
import Chrome
import Core
import Design
import PDFKit
import Project
import QuickLookThumbnailing
import Shell
import SwiftUI
import UniformTypeIdentifiers

struct AnswerFileActions: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    @Environment(\.session) private var session
    let file: AnswerFile
    var symbols = false
    @State private var saved = FileHandover.idle
    @State private var filed = FileHandover.idle
    @State private var mailed = FileHandover.idle
    @State private var filing = false
    @State private var anchor = AnchorBox()

    private var project: Bool { session?.answerProject != nil }

    private var choices: [Project] {
        guard let session else { return [] }
        return session.assembly.projects.projects.sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
    }

    var body: some View {
        buttons
            .task(id: session?.assembly.folders.connected) { await session?.assembly.projects.loadIfNeeded() }
    }

    @ViewBuilder
    private var buttons: some View {
        if symbols {
            HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                SymbolButton(help: help(saved, rest: "shell.answerFile.save", done: "shell.answerFile.saved"), glyph: saved == .done ? .tick : .save,
                             action: save)
                SymbolButton(help: projectHelp, glyph: filed == .done ? .tick : .folder, disabled: !placeable, action: place)
                    .background(AnchorMarker(box: anchor))
                SymbolButton(help: help(mailed, rest: "shell.answerFile.toMail", done: "shell.answerFile.mailed"), glyph: mailed == .done ? .tick : .envelope,
                             action: mail)
            }
        } else {
            ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step4)) {
                TextButton(label: appearance.text("shell.answerFile.preview"), kind: surface.button, size: .compact) {
                    session?.preview(file)
                } glyph: { Glyph.small(.eye) }
                    .help(appearance.text("shell.answerFile.preview"))
                TextButton(label: label(saved, rest: "shell.answerFile.save", done: "shell.answerFile.saved"), kind: surface.primary, size: .compact,
                           plate: surface.primaryPlate, action: save) { Glyph.small(saved == .done ? .tick : .save) }
                    .help(help(saved, rest: "shell.answerFile.save", done: "shell.answerFile.saved"))
                TextButton(label: label(filed, rest: "shell.answerFile.toProject", done: "shell.answerFile.inProject"), kind: surface.button,
                           size: .compact, disabled: !placeable, action: place) { Glyph.small(filed == .done ? .tick : .folder) }
                    .help(projectHelp)
                    .background(AnchorMarker(box: anchor))
                TextButton(label: label(mailed, rest: "shell.answerFile.toMail", done: "shell.answerFile.mailed"), kind: surface.button,
                           size: .compact, action: mail) { Glyph.small(mailed == .done ? .tick : .envelope) }
                    .help(help(mailed, rest: "shell.answerFile.toMail", done: "shell.answerFile.mailed"))
            }
        }
    }

    private var placeable: Bool { !filing && (project || !choices.isEmpty) }

    private var projectHelp: String {
        if project || filed != .idle { return help(filed, rest: "shell.answerFile.toProject", done: "shell.answerFile.inProject") }
        return appearance.string(choices.isEmpty ? "shell.answerFile.noProject" : "shell.answerFile.pickProject")
    }

    private func label(_ state: FileHandover, rest: String, done: String) -> Text {
        switch state {
        case .idle: appearance.text(rest)
        case .done: appearance.text(done)
        case .failed: appearance.text("shell.answerFile.failed")
        }
    }

    private func help(_ state: FileHandover, rest: String, done: String) -> String {
        switch state {
        case .idle: appearance.string(rest)
        case .done: appearance.string(done)
        case .failed(let key, let detail): detail ?? appearance.string(key)
        }
    }

    private func save() {
        guard let session else { return }
        let outcome = session.saveAnswer(file)
        if outcome != .idle { saved = outcome }
    }

    private func place() {
        guard filed != .done, !filing else { return }
        if project {
            deliver(into: nil)
            return
        }
        let entries: [MenuEntry] = [.head(id: "pick", label: appearance.text("shell.answerFile.pickProject"))] + choices.map { project in
            .row(MenuItem(id: project.id, label: Text(verbatim: project.title), meta: project.number.isEmpty ? nil : Text(verbatim: project.number)) {
                deliver(into: project.id)
            })
        }
        anchor.showMenu(entries)
    }

    private func deliver(into project: String?) {
        guard let session, filed != .done, !filing else { return }
        filing = true
        Task {
            filed = await session.fileAnswer(file, into: project)
            filing = false
        }
    }

    private func mail() {
        guard let session, mailed != .done else { return }
        mailed = session.mailAnswer(file)
    }
}
