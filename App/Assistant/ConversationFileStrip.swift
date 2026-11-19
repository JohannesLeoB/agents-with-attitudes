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

struct ConversationFileStrip: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession

    static func position(_ session: AppSession, appearance: Appearance) -> String {
        let files = session.conversationFiles
        let current = session.chat.preview?.id
        let index = files.firstIndex { $0.id == current }
        return index.map { appearance.format("shell.answerFile.position", Format.number($0 + 1), Format.number(files.count)) }
            ?? Format.number(files.count)
    }

    var body: some View {
        let files = session.conversationFiles
        let current = session.chat.preview?.id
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
