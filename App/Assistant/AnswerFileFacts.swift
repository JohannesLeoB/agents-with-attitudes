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
