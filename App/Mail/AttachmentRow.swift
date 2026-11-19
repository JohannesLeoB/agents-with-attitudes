import AppKit
import Chrome
import Core
import Design
import Mail
import PDFKit
import QuickLookUI
import SwiftUI
import UniformTypeIdentifiers
import WebKit

struct AttachmentRow: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    let card: OpenMessage
    let row: AttachmentEntry
    @State private var hovering = false
    @State private var opening = false
    @State private var anchor = AnchorBox()

    var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step12)) {
            Glyph(.doc)
                .foregroundStyle(appearance.color(\.sheetInkTertiary))
                .frame(width: CGFloat(Tokens.Size.symbolSize), height: CGFloat(Tokens.Size.symbolSize))
                .overlay(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.tile))
                    .strokeBorder(appearance.color(\.sheetLineStrong), lineWidth: CGFloat(Tokens.Size.hairline)))
            HStack(spacing: 0) {
                Text(verbatim: FileName.stem(row.name)).lineLimit(1).truncationMode(.tail)
                Text(verbatim: FileName.suffix(row.name)).lineLimit(1).fixedSize()
            }
            .font(.face(Tokens.TextSize.body, weight: Tokens.Weight.medium))
            .help(Text(verbatim: row.name))
            Text(verbatim: row.size)
                .font(.face(Tokens.TextSize.small))
                .foregroundStyle(appearance.color(\.sheetInkTertiary))
                .fixedSize()
            Spacer(minLength: 0)
            Glyph.small(.chevron).foregroundStyle(appearance.color(\.sheetInkTertiary))
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
        .frame(height: CGFloat(Tokens.Size.attachmentRowHeight))
        .background(Capsule().fill(hovering ? appearance.color(\.sheetWell) : Color.clear))
        .contentShape(Capsule())
        .help(Text(verbatim: row.name))
        .background(AnchorMarker(box: anchor))
        .onHover { hovering = $0 }
        .onTapGesture { menu() }
        .eventMonitor(.keyDown, active: hovering) { sample in togglePreview(sample) }
    }

    private func togglePreview(_ sample: EventSample) -> Bool {
        let event = sample.event
        guard event.charactersIgnoringModifiers == AttachmentPreview.toggleKey,
              event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
              !(event.window?.firstResponder is NSText) else { return false }
        if event.isARepeat || opening || AttachmentPreview.shared.close() { return true }
        opening = true
        run { data in
            opening = false
            return AttachmentPreview.show(data, name: row.name)
        } failed: {
            opening = false
        }
        return true
    }

    private func menu() {
        let entries = MenuLine.entries(MenuEngine.attachment(name: row.name, project: session.inbox.offersProjectFiles), appearance: appearance) { action in
            switch action {
            case .preview: run { AttachmentPreview.show($0, name: row.name) }
            case .print: run { AttachmentExport.printAttachment($0, name: row.name) }
            case .pdf: run { AttachmentExport.savePDF($0, name: row.name) }
            case .saveAs: run { AttachmentExport.save($0, name: row.name) }
            case .otherProject:
                ProjectFolderList.save(session, appearance: appearance, message: card.id, attachment: row, anchor: anchor)
            default: break
            }
        }
        anchor.showMenu(entries)
    }

    private func run(_ work: @escaping @MainActor (Data) -> Bool, failed: @escaping @MainActor () -> Void = {}) {
        let inbox = session.inbox
        let id = card.id
        let attachment = row.id
        Task {
            guard let data = await inbox.attachmentData(id, attachmentID: attachment) else { return failed() }
            if !work(data) { inbox.announce(.attachmentFailed) }
        }
    }
}

@MainActor
final class AttachmentPreview: NSObject, @preconcurrency QLPreviewPanelDataSource, @preconcurrency QLPreviewPanelDelegate {
    static let shared = AttachmentPreview()
    static let toggleKey = " "
    static let root = FileManager.default.temporaryDirectory.appendingPathComponent(AppIdentity.attachmentPreviewFolder, isDirectory: true)
    private var file: URL?

    static func show(_ data: Data, name: String) -> Bool {
        shared.discard()
        let folder = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let url = folder.appendingPathComponent((name as NSString).lastPathComponent)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: url)
        } catch {
            try? FileManager.default.removeItem(at: folder)
            return false
        }
        shared.file = url
        guard let panel = QLPreviewPanel.shared() else { return false }
        panel.dataSource = shared
        panel.delegate = shared
        panel.reloadData()
        panel.makeKeyAndOrderFront(nil)
        return true
    }

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        file == nil ? 0 : 1
    }

    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
        file.map { $0 as NSURL }
    }

    func previewPanel(_ panel: QLPreviewPanel!, handle event: NSEvent!) -> Bool {
        guard event.type == .keyDown, event.charactersIgnoringModifiers == Self.toggleKey else { return false }
        return close()
    }

    func close() -> Bool {
        guard QLPreviewPanel.sharedPreviewPanelExists(), let panel = QLPreviewPanel.shared(), panel.isVisible else { return false }
        panel.orderOut(nil)
        return true
    }

    func discard() {
        file = nil
        try? FileManager.default.removeItem(at: Self.root)
    }
}

@MainActor
enum AttachmentExport {
    static func pdf(_ data: Data, name: String) -> Data? {
        switch (name as NSString).pathExtension.lowercased() {
        case "pdf":
            return data
        case "txt":
            let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
            let info = NSPrintInfo.shared
            return MessagePDF.render(text: text, page: info.paperSize, margin: info.leftMargin)
        default:
            guard let image = NSImage(data: data), let page = PDFPage(image: image) else { return nil }
            let document = PDFDocument()
            document.insert(page, at: 0)
            return document.dataRepresentation()
        }
    }

    static func printAttachment(_ data: Data, name: String) -> Bool {
        guard let document = pdf(data, name: name) else { return false }
        return MessageExport.printPDF(document, name: name, scaling: .pageScaleDownToFit)
    }

    static func savePDF(_ data: Data, name: String) -> Bool {
        guard let document = pdf(data, name: name) else { return false }
        let panel = NSSavePanel()
        panel.appearance = ForeignContent.panel
        panel.allowedContentTypes = [.pdf]
        panel.isExtensionHidden = false
        panel.canSelectHiddenExtension = true
        panel.nameFieldStringValue = ((name as NSString).deletingPathExtension as NSString).appendingPathExtension("pdf") ?? name
        guard panel.runModal() == .OK, let url = panel.url else { return true }
        return (try? document.write(to: url)) != nil
    }

    static func save(_ data: Data, name: String) -> Bool {
        let panel = NSSavePanel()
        panel.appearance = ForeignContent.panel
        let type = UTType(filenameExtension: (name as NSString).pathExtension)
        if let type { panel.allowedContentTypes = [type] }
        panel.allowsOtherFileTypes = true
        panel.isExtensionHidden = false
        panel.canSelectHiddenExtension = true
        panel.nameFieldStringValue = name
        guard panel.runModal() == .OK, let url = panel.url else { return true }
        return (try? data.write(to: url)) != nil
    }
}
