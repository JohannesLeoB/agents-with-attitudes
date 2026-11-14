import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers

private struct PreviewImage: Identifiable {
    let name: String
    var id: String { name }
}

struct MediaTab: View {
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
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: Tok.Space.step8)], spacing: Tok.Space.step8) {
                if !item.imageFile.isEmpty {
                    tile(item.imageFile, isMain: true)
                } else {
                    ItemThumbnail(item: item, size: 84)
                }
                ForEach(item.extraImageList, id: \.self) { name in tile(name, isMain: false) }
            }
            HStack(spacing: Tok.Space.step8) {
                Button("Hauptbild wählen …") { chooseMain() }.buttonStyle(.alfa(.secondary))
                Button("Bild hinzufügen …") { addExtra() }.buttonStyle(.alfa(.secondary))
                Spacer(minLength: 0)
            }
        }

        linksSection

        SectionCard(title: "Anhänge", symbol: "paperclip") {
            if attachments.isEmpty {
                Text("Keine Anhänge").font(.alfaBody).foregroundStyle(Tok.C.ink3)
            }
            ForEach(attachments) { attachment in
                HStack(spacing: Tok.Space.step8) {
                    Image(systemName: "doc.text").foregroundStyle(Tok.C.ink3)
                    Text(attachment.title).font(.alfaBody).foregroundStyle(Tok.C.ink).lineLimit(1)
                    Spacer(minLength: 0)
                    AlfaIconButton(symbol: "arrow.up.forward.square", help: "Öffnen") { AttachmentStore.open(attachment.filename) }
                    AlfaIconButton(symbol: "minus.circle", help: "Anhang entfernen", tint: Tok.C.signal) { remove(attachment) }
                }
            }
            Button("PDF anhängen …") { attach() }.buttonStyle(.alfa(.secondary))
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
                    Link(destination: entry.2) { Label(entry.0, systemImage: entry.1).font(.alfaBody) }
                        .foregroundStyle(Tok.C.ink)
                }
            }
        }
    }

    private func tile(_ name: String, isMain: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: Tok.Radius.row, style: .continuous).fill(Tok.C.lane)
            if let image = ImageStore.image(named: name) {
                Image(nsImage: image).resizable().scaledToFit().padding(6)
            } else {
                Image(systemName: "photo").foregroundStyle(Tok.C.mark).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if isMain {
                Image(systemName: "star.fill").font(.system(size: 9)).foregroundStyle(Tok.C.ink3).padding(5)
            }
        }
        .frame(width: 84, height: 84)
        .overlay(RoundedRectangle(cornerRadius: Tok.Radius.row, style: .continuous)
            .strokeBorder(Tok.C.line, lineWidth: Tok.Size.hairline))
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
    let name: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: Tok.Space.step12) {
            if let image = ImageStore.image(named: name) {
                Image(nsImage: image).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text("Bild nicht gefunden.").font(.alfaBody).foregroundStyle(Tok.C.ink3)
            }
            HStack {
                Text(name).font(.alfaSmall).foregroundStyle(Tok.C.ink3).lineLimit(1)
                Spacer()
                Button("Schließen") { dismiss() }.buttonStyle(.alfa(.primary)).keyboardShortcut(.cancelAction)
            }
        }
        .padding(Tok.Space.step20)
        .frame(minWidth: 560, minHeight: 560)
        .background(Tok.C.lane)
    }
}
