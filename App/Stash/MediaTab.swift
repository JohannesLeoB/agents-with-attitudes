import AppKit
import Chrome
import Design
import QuickLook
import Shell
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct MediaTab: View {
    @Environment(\.appearance) private var appearance
    @Bindable var item: Item
    @Query private var attachments: [Attachment]

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var preview: URL?

    init(item: Item) {
        self.item = item
        let position = item.position
        _attachments = Query(filter: #Predicate<Attachment> { $0.itemPosition == position },
                             sort: [SortDescriptor(\.added)])
    }

    private var pictures: [String] { ([item.imageFile] + item.extraImageList).filter { !$0.isEmpty } }

    var body: some View {
        head("stash.media.pictures")
        VStack(alignment: .leading, spacing: Raster.listInset) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(Tokens.Size.pictureGridMinimum)), spacing: Raster.listInset, alignment: .top)],
                      spacing: Raster.listInset) {
                ForEach(pictures, id: \.self) { name in tile(name, isMain: name == item.imageFile) }
            }
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                TextButton(label: appearance.text("stash.media.chooseMain"), kind: .neutral) { chooseMain() }
                TextButton(label: appearance.text("stash.media.addPicture"), kind: .neutral) { addExtra() }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, Raster.markEdge)
        .quickLookPreview($preview, in: pictures.map { ImageStore.folder.appendingPathComponent($0) })

        linksSection

        head("stash.media.attachments")
        VStack(alignment: .leading, spacing: Raster.listInset) {
            if attachments.isEmpty {
                Text(verbatim: appearance.string("stash.media.attachments.empty")).designText(\.inkTertiary, size: Tokens.TextSize.body)
            }
            ForEach(attachments) { attachment in
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    AttachmentChip(name: attachment.title) { Glyph.small(.doc) }
                    Spacer(minLength: 0)
                    SymbolButton(help: appearance.string("stash.attachment.open"), glyph: .export, customPath: StashGlyph.path("arrow.up.forward.square")) {
                        AttachmentStore.open(attachment.filename)
                    }
                    SymbolButton(help: appearance.string("stash.attachment.remove"), glyph: .minus, tone: \.signal) { remove(attachment) }
                }
            }
            TextButton(label: appearance.text("stash.media.attach"), kind: .neutral) { attach() }
        }
        .padding(.horizontal, Raster.markEdge)
    }

    private func head(_ key: String) -> some View {
        SectionHead(text: appearance.text(key))
            .padding(.horizontal, Raster.listInset)
    }

    @ViewBuilder
    private var linksSection: some View {
        let candidates: [(String, String)] = [
            ("stash.media.link.product", item.productLink),
            ("stash.media.link.datasheet", item.datasheetLink),
            ("stash.media.link.reorder", item.referenceLink),
        ]
        let valid = candidates.compactMap { entry -> (String, URL)? in
            guard !DatasetShape.blank(entry.1), let url = URL(string: entry.1) else { return nil }
            return (entry.0, url)
        }
        if !valid.isEmpty {
            head("stash.media.links")
            ForEach(valid, id: \.0) { entry in
                FieldRow(label: appearance.text(entry.0), labelFit: .whole) {
                    Link(destination: entry.1) {
                        Text(verbatim: entry.1.host() ?? entry.1.absoluteString).font(.face(Tokens.TextSize.body)).lineLimit(1).truncationMode(.middle)
                    }
                }
            }
        }
    }

    private func tile(_ name: String, isMain: Bool) -> some View {
        PictureTile(image: ImageStore.image(named: name), glyph: .attach, title: Text(verbatim: name),
                    badge: isMain ? appearance.text("stash.media.main") : nil)
            .help(Text(verbatim: name))
            .onTapGesture { preview = ImageStore.folder.appendingPathComponent(name) }
            .accessibilityAddTraits(.isButton)
            .contextMenu {
                if !isMain { Button(appearance.string("stash.media.makeMain")) { promote(name) } }
                Button(appearance.string("stash.media.removePicture"), role: .destructive) { removeImage(name, isMain: isMain) }
            }
    }

    private func pickImages(multiple: Bool) -> [URL] {
        let panel = NSOpenPanel()
        panel.title = appearance.string("stash.media.pick")
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = multiple
        return panel.runModal() == .OK ? panel.urls : []
    }

    private func store(_ url: URL, tag: String) -> String? {
        try? ImageStore.importImage(from: url, preferredName: ImageStore.uniqueName(position: item.position, tag: tag, from: url))
    }

    private func chooseMain() {
        guard let url = pickImages(multiple: false).first, let name = store(url, tag: "custom") else { return }
        item.imageFile = name
        context.saveLogged()
    }

    private func addExtra() {
        var list = item.extraImageList
        for url in pickImages(multiple: true) {
            if let name = store(url, tag: "extra") { list.append(name) }
        }
        item.extraImages = list.joined(separator: "|")
        context.saveLogged()
    }

    private func promote(_ name: String) {
        var list = item.extraImageList.filter { $0 != name }
        if !item.imageFile.isEmpty { list.insert(item.imageFile, at: 0) }
        item.imageFile = name
        item.extraImages = list.joined(separator: "|")
        context.saveLogged()
    }

    private func removeImage(_ name: String, isMain: Bool) {
        if isMain { item.imageFile = "" } else {
            item.extraImages = item.extraImageList.filter { $0 != name }.joined(separator: "|")
        }
        context.saveLogged()
    }

    private func attach() {
        let panel = NSOpenPanel()
        panel.title = appearance.string("stash.media.attach.title")
        panel.allowedContentTypes = [.pdf]
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            do {
                let stored = try AttachmentStore.add(from: url, position: item.position)
                context.insert(Attachment(itemPosition: item.position, filename: stored, title: url.lastPathComponent))
            } catch { app.fail(error, title: appearance.string("stash.media.attach.failed")) }
        }
        context.saveLogged()
    }

    private func remove(_ attachment: Attachment) {
        AttachmentStore.remove(attachment.filename)
        context.delete(attachment)
        context.saveLogged()
    }
}
