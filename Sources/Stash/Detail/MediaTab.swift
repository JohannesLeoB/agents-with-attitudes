import Shell
import Chrome
import Design
import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers

private struct PreviewImage: Identifiable {
    let name: String
    var id: String { name }
}

struct MediaTab: View {
    @Environment(\.appearance) private var appearance
    @Bindable var item: Item
    @Query private var attachments: [Attachment]

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var preview: PreviewImage?

    init(item: Item) {
        self.item = item
        let position = item.position
        _attachments = Query(filter: #Predicate<Attachment> { $0.itemPosition == position },
                             sort: [SortDescriptor(\.added)])
    }

    var body: some View {
        SectionCard(title: "Bilder", symbol: "photo") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: Tokens.Spacing.step8)], spacing: Tokens.Spacing.step8) {
                if !item.imageFile.isEmpty {
                    tile(item.imageFile, isMain: true)
                } else {
                    ItemThumbnail(item: item, size: 84)
                }
                ForEach(item.extraImageList, id: \.self) { name in tile(name, isMain: false) }
            }
            HStack(spacing: Tokens.Spacing.step8) {
                TextButton(label: Text(verbatim: "Hauptbild wählen …"), kind: .neutral) { chooseMain() }
                TextButton(label: Text(verbatim: "Bild hinzufügen …"), kind: .neutral) { addExtra() }
                Spacer(minLength: 0)
            }
        }

        linksSection

        SectionCard(title: "Anhänge", symbol: "paperclip") {
            if attachments.isEmpty {
                Text("Keine Anhänge").font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.inkTertiary))
            }
            ForEach(attachments) { attachment in
                HStack(spacing: Tokens.Spacing.step8) {
                    Image(systemName: "doc.text").foregroundStyle(appearance.color(\.inkTertiary))
                    Text(attachment.title).font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.ink)).lineLimit(1)
                    Spacer(minLength: 0)
                    SymbolButton(help: appearance.string("stash.attachment.open"), glyph: .export, customPath: StashGlyph.path("arrow.up.forward.square")) {
                        AttachmentStore.open(attachment.filename)
                    }
                    SymbolButton(help: appearance.string("stash.attachment.remove"), glyph: .minus, tone: \.signal) { remove(attachment) }
                }
            }
            TextButton(label: Text(verbatim: "PDF anhängen …"), kind: .neutral) { attach() }
        }
        .sheet(item: $preview) { shown in
            ImagePreviewSheet(name: shown.name)
        }
    }

    @ViewBuilder
    private var linksSection: some View {
        let candidates: [(String, String, String)] = [
            ("Produktseite", "safari", item.productLink),
            ("Datenblatt", "doc.text", item.datasheetLink),
            ("Nachbestellen / Suche", "cart", item.referenceLink)
        ]
        let valid = candidates.compactMap { entry -> (String, String, URL)? in
            guard !entry.2.isEmpty, let url = URL(string: entry.2) else { return nil }
            return (entry.0, entry.1, url)
        }
        if !valid.isEmpty {
            SectionCard(title: "Links", symbol: "link") {
                ForEach(valid, id: \.0) { entry in
                    Link(destination: entry.2) { Label(entry.0, systemImage: entry.1).font(.face(Tokens.TextSize.body)) }
                        .foregroundStyle(appearance.color(\.ink))
                }
            }
        }
    }

    private func tile(_ name: String, isMain: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous).fill(appearance.color(\.lane))
            if let image = ImageStore.image(named: name) {
                Image(nsImage: image).resizable().scaledToFit().padding(6)
            } else {
                Image(systemName: "photo").foregroundStyle(appearance.color(\.mark)).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if isMain {
                Image(systemName: "star.fill").font(.system(size: 9)).foregroundStyle(appearance.color(\.inkTertiary)).padding(5)
            }
        }
        .frame(width: 84, height: 84)
        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous)
            .strokeBorder(appearance.color(\.line), lineWidth: Tokens.Size.hairline))
        .contentShape(Rectangle())
        .onTapGesture { preview = PreviewImage(name: name) }
        .accessibilityAddTraits(.isButton)
        .contextMenu {
            if !isMain { Button("Als Hauptbild setzen") { promote(name) } }
            Button("Entfernen", role: .destructive) { removeImage(name, isMain: isMain) }
        }
    }

    private func pickImages(multiple: Bool) -> [URL] {
        let panel = NSOpenPanel()
        panel.title = "Bild wählen"
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = multiple
        return panel.runModal() == .OK ? panel.urls : []
    }

    private func store(_ url: URL, tag: String) -> String? {
        let ext = url.pathExtension.isEmpty ? "png" : url.pathExtension.lowercased()
        let name = "pos_\(item.position)_\(tag)_\(Int(Date().timeIntervalSince1970))_\(Int.random(in: 100...999)).\(ext)"
        return try? ImageStore.importImage(from: url, preferredName: name)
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
        panel.title = "PDF anhängen"
        panel.allowedContentTypes = [.pdf]
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            do {
                let stored = try AttachmentStore.add(from: url, position: item.position)
                context.insert(Attachment(itemPosition: item.position, filename: stored, title: url.lastPathComponent))
            } catch { app.fail(error, title: "Anhängen fehlgeschlagen") }
        }
        context.saveLogged()
    }

    private func remove(_ attachment: Attachment) {
        AttachmentStore.remove(attachment.filename)
        context.delete(attachment)
        context.saveLogged()
    }
}

private struct ImagePreviewSheet: View {
    @Environment(\.appearance) private var appearance
    let name: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: Tokens.Spacing.step12) {
            if let image = ImageStore.image(named: name) {
                Image(nsImage: image).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text("Bild nicht gefunden.").font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.inkTertiary))
            }
            HStack {
                Text(name).font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary)).lineLimit(1)
                Spacer()
                TextButton(label: Text(verbatim: "Schließen"), kind: .accent) { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(Tokens.Spacing.step20)
        .frame(minWidth: 560, minHeight: 560)
        .background(appearance.color(\.lane))
    }
}
