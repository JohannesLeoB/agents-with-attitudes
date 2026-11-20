import AppKit
import Assistant
import Chrome
import Core
import Design
import Project
import QuickLookThumbnailing
import Shell
import SwiftUI
import UniformTypeIdentifiers

struct AnswerFileCard: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    let file: AnswerFile
    @State private var facts = ""
    @State private var scrolled = false

    private var line: String {
        guard let lines = file.lines else { return "" }
        if lines.upperBound == Int.max { return appearance.format("shell.answerFile.markedFrom", String(lines.lowerBound)) }
        return appearance.format("shell.answerFile.marked", String(lines.lowerBound), String(lines.upperBound))
    }

    private var detail: String {
        if facts.isEmpty || line.isEmpty { return facts.isEmpty ? line : facts }
        return appearance.format("shell.answerFile.detail", facts, line)
    }

    var body: some View {
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, fold: LaneFold(desk: session.desk, lane: .trailing, name: file.name)) {
                HeaderTitle(text: Text(verbatim: file.name), detail: detail.isEmpty ? nil : Text(verbatim: detail), help: Text(verbatim: file.name))
            } actions: {
                AnswerFileActions(file: file, symbols: true)
                TextButton(label: appearance.text(session.desk.spreading ? "shell.answerFile.small" : "shell.answerFile.large"), kind: .neutral,
                           size: .compact) {
                    session.desk.spreading ? session.desk.unspread() : session.desk.spread(.trailing)
                }
                if session.answerProject != nil {
                    TextButton(label: appearance.text("shell.answerFile.projects"), kind: .neutral, size: .compact, action: session.openInProjects)
                }
                SymbolButton(help: appearance.string("shell.answerFile.close"), glyph: .close) {
                    session.desk.unspread()
                    session.chat.preview = nil
                }
            }
            if let url = session.answerURL(file) {
                AnswerFileBody(url: url, lines: file.lines)
            } else {
                ContentPlaceholder(kind: .failed, text: appearance.text("shell.answerFile.missing")) {
                    Glyph(.alert)
                } action: {
                    EmptyView()
                }
            }
        }
        .readsScrollEdge($scrolled)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .task(id: file.id) {
            guard let url = session.answerURL(file) else { return }
            facts = AnswerFileFacts.detail(url, appearance: appearance)
        }
    }
}

private struct AnswerFileBody: View {
    @Environment(\.appearance) private var appearance
    let url: URL
    let lines: ClosedRange<Int>?
    @State private var text: [String]?
    @State private var loaded = false

    var body: some View {
        Group {
            if let text {
                textSheet(text)
            } else if AnswerFileFacts.isText(url) && !loaded {
                Color.clear
            } else {
                MediaPreview(url: url, stamp: url.path)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: url) {
            guard AnswerFileFacts.isText(url), !AnswerFileFacts.isPDF(url) else { return }
            text = AnswerFileFacts.lines(url)
            loaded = true
        }
    }

    private func textSheet(_ rows: [String]) -> some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        let marked = lines?.contains(index + 1) ?? false
                        Text(verbatim: row.isEmpty ? " " : row)
                            .designText(marked ? \.ink : \.inkSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                            .background(marked ? appearance.color(\.selection) : Color.clear)
                            .id(index + 1)
                    }
                }
                .padding(.vertical, CGFloat(Tokens.Spacing.step12))
            }
            .scrollIndicators(.automatic)
            .scrollEdge()
            .onAppear {
                if let first = lines?.lowerBound { reader.scrollTo(first, anchor: .top) }
            }
        }
    }
}
