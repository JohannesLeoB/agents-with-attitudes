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

    @Environment(StashState.self) private var app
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
        .quickLookPreview($preview, in: pictures.map(app.images.url))

        linksSection

        head("stash.media.attachments")
        VStack(alignment: .leading, spacing: Raster.listInset) {
            if attachments.isEmpty {
                Text(verbatim: appearance.string("stash.media.attachments.empty")).designText(\.inkTertiary)
            }
            ForEach(attachments) { attachment in
                HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    AttachmentChip(name: attachment.title) { Glyph.small(.doc) }
                    Spacer(minLength: 0)
                    SymbolButton(help: appearance.string("shell.action.open"), glyph: .openLink) {
                        if !app.attachments.open(attachment.filename) {
                            app.fail(CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: attachment.title]),
                                     title: Phrase("stash.media.attach.unopened"))
                        }
                    }
                    SymbolButton(help: appearance.string("stash.attachment.remove"), glyph: .minus, tone: \.signal) { remove(attachment) }
                }
            }
            TextButton(label: appearance.text("stash.media.attach"), kind: .neutral) { attach() }
        }
        .padding(.horizontal, Raster.markEdge)
    }

    private func head(_ key: String) -> some View {
        BlockHead(text: appearance.text(key))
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
                        Text(verbatim: entry.1.host() ?? entry.1.absoluteString).typeStyle(Tokens.TextStyle.body).lineLimit(1).truncationMode(.middle)
                    }
                }
            }
        }
    }

    private func tile(_ name: String, isMain: Bool) -> some View {
        PictureTile(image: app.images.image(named: name), glyph: .attach, title: Text(verbatim: name),
                    badge: isMain ? appearance.text("stash.media.main") : nil)
            .help(Text(verbatim: name))
            .onTapGesture { preview = app.images.url(of: name) }
            .accessibilityAddTraits(.isButton)
            .overlay {
                RightClickOverlay { point in
                    MenuPanel.shared.show(entries: menu(name, isMain: isMain), anchor: .point(point), window: NSApp.keyWindow, appearance: appearance)
                }
            }
    }

    private func menu(_ name: String, isMain: Bool) -> [MenuEntry] {
        let main = MenuItem(id: "picture.main", label: appearance.text("stash.media.makeMain")) { promote(name) }
        let remove = MenuItem(id: "picture.remove", label: appearance.text("shell.action.remove"), danger: true) { removeImage(name, isMain: isMain) }
        return (isMain ? [remove] : [main, remove]).map(MenuEntry.row)
    }

    private func pickImages(multiple: Bool) -> [URL] {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.title = appearance.string("stash.media.pick")
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = multiple
        return panel.runModal() == .OK ? panel.urls : []
    }

    private func store(_ url: URL, tag: String) -> String? {
        do {
            return try app.images.importImage(from: url, position: item.position, tag: tag)
        } catch {
            app.fail(error, title: Phrase("stash.media.picture.failed"))
            return nil
        }
    }

    private func chooseMain() {
        guard let url = pickImages(multiple: false).first, ItemPicture.choose(url, for: item, app: app) else { return }
        context.saveLogged()
    }

    private func addExtra() {
        var list = item.extraImageList
        for url in pickImages(multiple: true) {
            if let name = store(url, tag: "extra") { list.append(name) }
        }
        item.extraImageList = list
        context.saveLogged()
    }

    private func promote(_ name: String) {
        var list = item.extraImageList.filter { $0 != name }
        if !item.imageFile.isEmpty { list.insert(item.imageFile, at: 0) }
        item.imageFile = name
        item.extraImageList = list
        context.saveLogged()
    }

    private func removeImage(_ name: String, isMain: Bool) {
        if isMain { item.imageFile = "" } else {
            item.extraImageList = item.extraImageList.filter { $0 != name }
        }
        context.saveLogged()
    }

    private func attach() {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.title = appearance.string("stash.media.attach.title")
        panel.allowedContentTypes = [.pdf]
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            do {
                let stored = try app.attachments.add(from: url, position: item.position)
                context.insert(Attachment(itemPosition: item.position, filename: stored, title: url.lastPathComponent))
            } catch { app.fail(error, title: Phrase("stash.media.attach.failed")) }
        }
        context.saveLogged()
    }

    private func remove(_ attachment: Attachment) {
        let filename = attachment.filename
        guard context.savePending() else { return }
        context.delete(attachment)
        guard context.saveLogged() else { return context.rollback() }
        do { try app.attachments.remove(filename) } catch { app.fail(error, title: Phrase("stash.media.attach.unremoved")) }
    }
}
