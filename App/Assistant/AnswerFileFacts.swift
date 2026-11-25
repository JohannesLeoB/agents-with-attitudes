import AppKit
import Chrome
import Core
import Design
import PDFKit
import QuickLookThumbnailing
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

    enum Measure: Sendable {
        case pages(Int), image(String), lines(Int), size(String)
    }

    /// Reads the file away from the main thread: page count, size or line count.
    static func measure(_ url: URL) async -> Measure {
        if isPDF(url), let pages = PDFDocument(url: url)?.pageCount { return .pages(pages) }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Format.bytes) ?? ""
        if type(url)?.conforms(to: .image) == true { return .image(size) }
        if isText(url), let lines = await lines(url) { return .lines(lines.count) }
        return .size(size)
    }

    @MainActor
    static func detail(_ url: URL, appearance: Appearance) async -> String {
        switch await measure(url) {
        case .pages(let pages): appearance.count("shell.answerFile.pdf", pages)
        case .image(let size): appearance.format("shell.answerFile.image", size)
        case .lines(let count): appearance.count("shell.answerFile.text", count)
        case .size(let size): size
        }
    }

    static func tag(_ name: String) -> String {
        (name as NSString).pathExtension.uppercased()
    }

    static func picture(_ url: URL, scale: CGFloat) async -> NSImage? {
        let side = CGSize(width: Tokens.Size.fileThumbWidth, height: Tokens.Size.filePaperHeight)
        let request = QLThumbnailGenerator.Request(fileAt: url, size: side, scale: scale, representationTypes: .thumbnail)
        return try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage
    }

    static func lines(_ url: URL) async -> [String]? {
        if let text = try? String(contentsOf: url, encoding: .utf8) { return text.components(separatedBy: "\n") }
        guard type(url)?.conforms(to: .text) == true, let text = try? String(contentsOf: url, encoding: .windowsCP1252) else { return nil }
        return text.components(separatedBy: "\n")
    }
}
