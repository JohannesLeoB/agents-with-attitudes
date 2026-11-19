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
