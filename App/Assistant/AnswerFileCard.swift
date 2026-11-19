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
        if isText(url), let lines = lines(url) {
            return appearance.format("shell.answerFile.text", Format.number(lines.count))
        }
        return size
    }

    static func tag(_ name: String) -> String {
        (name as NSString).pathExtension.uppercased()
    }

    static func picture(_ url: URL, scale: CGFloat) async -> NSImage? {
        let side = CGSize(width: Tokens.Size.fileThumbWidth, height: Tokens.Size.filePaperHeight)
        let request = QLThumbnailGenerator.Request(fileAt: url, size: side, scale: scale, representationTypes: .thumbnail)
        return try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage
    }

    static func lines(_ url: URL) -> [String]? {
        if let text = try? String(contentsOf: url, encoding: .utf8) { return text.components(separatedBy: "\n") }
        guard type(url)?.conforms(to: .text) == true, let text = try? String(contentsOf: url, encoding: .windowsCP1252) else { return nil }
        return text.components(separatedBy: "\n")
    }
}

struct AssistantFiles: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let files: [AnswerFile]
    var caption = true

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            if caption {
                Text(verbatim: appearance.count("shell.answerFile.ready", files.count))
                    .typeStyle(Tokens.TextStyle.caption)
                    .foregroundStyle(appearance.color(surface.ink.tertiary))
            }
            ForEach(files) { file in
                AnswerFileTile(file: file, framed: caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AnswerFileTile: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    @Environment(\.session) private var session
    @Environment(\.displayScale) private var scale
    let file: AnswerFile
    let framed: Bool
    @State private var detail = ""
    @State private var picture: NSImage?

    var body: some View {
        HStack(alignment: .top, spacing: CGFloat(Tokens.Spacing.step12)) {
            Button { session?.preview(file) } label: {
                FilePaper(tag: AnswerFileFacts.tag(file.name), picture: picture)
                    .frame(width: CGFloat(Tokens.Size.fileThumbWidth))
            }
            .buttonStyle(PressScaleButtonStyle(scale: Tokens.Scale.pressTile))
            .pointerStyle(.link)
            .help(appearance.text("shell.answerFile.preview"))
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step2)) {
                Text(verbatim: file.name)
                    .designText(surface.ink.primary, size: Tokens.TextSize.body, weight: .medium)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if !detail.isEmpty {
                    Text(verbatim: detail)
                        .designText(surface.ink.tertiary, size: Tokens.TextSize.small)
                        .lineLimit(1)
                }
                AnswerFileActions(file: file)
                    .padding(.top, CGFloat(Tokens.Spacing.step4))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(framed ? CGFloat(Tokens.Spacing.step8) : 0)
        .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(framed ? appearance.color(surface.field) : Color.clear))
        .task(id: file.id) {
            guard let url = session?.answerURL(file) else { return }
            detail = AnswerFileFacts.detail(url, appearance: appearance)
            picture = await AnswerFileFacts.picture(url, scale: scale)
        }
    }
}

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
        if symbols {
            HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                SymbolButton(help: help(saved, rest: "shell.answerFile.save", done: "shell.answerFile.saved"), glyph: saved == .done ? .tick : .save,
                             action: save)
                SymbolButton(help: projectHelp, glyph: filed == .done ? .tick : .folder, disabled: !placeable, action: place)
                    .background(AnchorMarker(box: anchor))
                SymbolButton(help: help(mailed, rest: "shell.answerFile.toMail", done: "shell.answerFile.toMail"), glyph: .envelope, action: mail)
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
                TextButton(label: label(mailed, rest: "shell.answerFile.toMail", done: "shell.answerFile.toMail"), kind: surface.button,
                           size: .compact, action: mail) { Glyph.small(.envelope) }
                    .help(help(mailed, rest: "shell.answerFile.toMail", done: "shell.answerFile.toMail"))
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
        case .failed(let reason): reason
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
        guard let session else { return }
        mailed = session.mailAnswer(file)
    }
}

struct AnswerFileCard: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    let file: AnswerFile
    @State private var facts = ""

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
            LaneHead(lane: .trailing, fold: LaneFold(desk: session.desk, lane: .trailing, name: file.name)) {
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
                    session.conversation.preview = nil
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .task(id: file.id) {
            guard let url = session.answerURL(file) else { return }
            facts = AnswerFileFacts.detail(url, appearance: appearance)
        }
    }
}

struct ConversationFileStrip: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession

    static func position(_ session: AppSession, appearance: Appearance) -> String {
        let files = session.conversationFiles
        let current = session.conversation.preview?.id
        let index = files.firstIndex { $0.id == current }
        return index.map { appearance.format("shell.answerFile.position", Format.number($0 + 1), Format.number(files.count)) }
            ?? Format.number(files.count)
    }

    var body: some View {
        let files = session.conversationFiles
        let current = session.conversation.preview?.id
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
            HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                appearance.text("shell.answerFile.strip")
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: Self.position(session, appearance: appearance))
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .monospacedDigit()
                if files.count > 1 {
                    SymbolButton(help: appearance.string("shell.answerFile.previous"), glyph: .previous, ringed: false, hover: .fill) {
                        session.stepPreview(-1)
                    }
                    SymbolButton(help: appearance.string("shell.answerFile.next"), glyph: .next, ringed: false, hover: .fill) {
                        session.stepPreview(1)
                    }
                }
            }
            .padding(.leading, CGFloat(Tokens.Spacing.step8))
            .frame(height: Raster.row)
            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                        ForEach(files) { file in
                            AnswerFileThumb(file: file, selected: file.id == current) { session.preview(file) }
                                .id(file.id)
                        }
                    }
                    .padding(CGFloat(Tokens.Spacing.step2))
                }
                .scrollIndicators(.never)
                .onChange(of: current) { _, next in
                    guard let next else { return }
                    withAnimation(appearance.ease(Tokens.Duration.toggle)) { reader.scrollTo(next, anchor: .center) }
                }
            }
        }
        .padding([.horizontal, .bottom], CGFloat(Tokens.Spacing.step8))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(appearance.color(\.line))
                .frame(height: CGFloat(Tokens.Size.hairline))
        }
    }
}

private struct AnswerFileThumb: View {
    @Environment(\.session) private var session
    @Environment(\.displayScale) private var scale
    let file: AnswerFile
    let selected: Bool
    let action: () -> Void
    @State private var picture: NSImage?

    var body: some View {
        Button(action: action) {
            PictureTile(paper: FilePaper(tag: AnswerFileFacts.tag(file.name), picture: picture, size: .compact), title: Text(verbatim: file.name),
                        selected: selected)
        }
        .buttonStyle(PressScaleButtonStyle(scale: Tokens.Scale.pressTile))
        .help(Text(verbatim: file.name))
        .task(id: file.id) {
            guard let url = session?.answerURL(file) else { return }
            picture = await AnswerFileFacts.picture(url, scale: scale)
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
            if AnswerFileFacts.isPDF(url) {
                PDFSheet(url: url)
            } else if let text {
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
