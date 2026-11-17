import AppKit
import Assistant
import Chrome
import Core
import Design
import PDFKit
import Shell
import SwiftUI
import UniformTypeIdentifiers

enum AnswerFileFacts {
    static func type(_ url: URL) -> UTType? {
        UTType(filenameExtension: url.pathExtension)
    }

    static func isPDF(_ url: URL) -> Bool { type(url)?.conforms(to: .pdf) == true }

    static func isText(_ url: URL) -> Bool {
        guard let type = type(url) else { return true }
        return type.conforms(to: .text) || type.conforms(to: .sourceCode) || type.conforms(to: .json)
    }

    static func detail(_ url: URL, appearance: Appearance) -> String {
        if isPDF(url), let pages = PDFDocument(url: url)?.pageCount {
            return appearance.format("shell.answerFile.pdf", Format.number(pages))
        }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Format.bytes) ?? ""
        if type(url)?.conforms(to: .image) == true { return appearance.format("shell.answerFile.image", size) }
        if isText(url), let text = try? String(contentsOf: url, encoding: .utf8) {
            return appearance.format("shell.answerFile.text", Format.number(text.components(separatedBy: "\n").count))
        }
        return size
    }
}

struct AssistantFiles: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    @Environment(\.session) private var session
    let files: [AnswerFile]

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
            Text(verbatim: appearance.count("shell.answerFile.ready", files.count))
                .typeStyle(Tokens.TextStyle.caption)
                .foregroundStyle(appearance.color(surface.ink.tertiary))
            ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step8)) {
                ForEach(files) { file in
                    AnswerFileChip(file: file)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AnswerFileChip: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    @Environment(\.session) private var session
    let file: AnswerFile
    @State private var detail = ""

    var body: some View {
        AttachmentChip(name: file.name, size: detail, detail: appearance.string("shell.answerFile.open"), inverted: surface == .panel) {
            Glyph.small(.doc)
        }
        .contentShape(Capsule())
        .onTapGesture { session?.preview(file) }
        .pointerStyle(.link)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { session?.preview(file) }
        .task(id: file.id) {
            guard let url = session?.answerURL(file) else { return }
            detail = AnswerFileFacts.detail(url, appearance: appearance)
        }
    }
}

struct AnswerFileCard: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    let file: AnswerFile
    @State private var large = false

    private var line: String {
        guard let lines = file.lines else { return "" }
        return appearance.format("shell.answerFile.marked", String(lines.lowerBound), String(lines.upperBound))
    }

    var body: some View {
        VStack(spacing: 0) {
            LaneHead(lane: .trailing, fold: LaneFold(desk: session.desk, lane: .trailing, name: file.name)) {
                HeaderTitle(text: Text(verbatim: file.name), detail: line.isEmpty ? nil : Text(verbatim: line), help: Text(verbatim: file.name))
            } actions: {
                TextButton(label: appearance.text(large ? "shell.answerFile.small" : "shell.answerFile.large"), kind: .neutral, size: .compact) {
                    large ? session.desk.resetLane() : session.desk.spread(.trailing)
                    large.toggle()
                }
                if session.answerProject != nil {
                    TextButton(label: appearance.text("shell.answerFile.projects"), kind: .neutral, size: .compact, action: session.openInProjects)
                }
                SymbolButton(help: appearance.string("shell.answerFile.close"), glyph: .close) { session.conversation.preview = nil }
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct AnswerFileBody: View {
    @Environment(\.appearance) private var appearance
    let url: URL
    let lines: ClosedRange<Int>?
    @State private var text: [String]?

    var body: some View {
        Group {
            if AnswerFileFacts.isPDF(url) {
                PDFSheet(url: url)
            } else if let text {
                textSheet(text)
            } else if AnswerFileFacts.isText(url) {
                Color.clear
            } else {
                MediaPreview(url: url, stamp: url.path)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: url) {
            guard AnswerFileFacts.isText(url), !AnswerFileFacts.isPDF(url) else { return }
            text = (try? String(contentsOf: url, encoding: .utf8))?.components(separatedBy: "\n")
        }
    }

    private func textSheet(_ rows: [String]) -> some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        let marked = lines?.contains(index + 1) ?? false
                        Text(verbatim: row.isEmpty ? " " : row)
                            .designText(marked ? \.ink : \.inkSecondary, size: Tokens.TextSize.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                            .background(marked ? appearance.color(\.selection) : Color.clear)
                            .id(index + 1)
                    }
                }
                .padding(.vertical, CGFloat(Tokens.Spacing.step12))
            }
            .scrollIndicators(.automatic)
            .onAppear {
                if let first = lines?.lowerBound { reader.scrollTo(first, anchor: .top) }
            }
        }
    }
}

private struct PDFSheet: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.document = PDFDocument(url: url)
        return view
    }

    func updateNSView(_ view: PDFView, context: Context) {
        guard view.document?.documentURL != url else { return }
        view.document = PDFDocument(url: url)
    }
}
