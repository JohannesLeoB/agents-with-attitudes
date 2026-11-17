import AppKit
import Chrome
import Core
import Design
import QuickLookUI
import Shell
import Stash
import SwiftUI

struct MediaDetailLane: View {
    let media: MediaFolderState
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @State private var scrolled = false

    var body: some View {
        VStack(spacing: 0) {
            if let file = media.selected {
                head(file)
                ScrollView {
                    MediaFileDetail(media: media, file: file).id(file.id)
                }
                .scrollEdge($scrolled)
            } else {
                LaneHead(scrolled: scrolled, lane: .trailing,
                         fold: desk.map { LaneFold(desk: $0, lane: .trailing, name: appearance.string("stash.media.overview")) }) {
                    HeaderTitle(text: appearance.text("stash.media.overview"))
                }
                ScrollView {
                    MediaOverviewCard(media: media)
                }
                .scrollEdge($scrolled)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func head(_ file: MediaFile) -> some View {
        LaneHead(scrolled: scrolled, lane: .trailing, fold: desk.map { LaneFold(desk: $0, lane: .trailing, name: file.name) }) {
            HeaderTitle(text: Text(verbatim: file.name), help: Text(verbatim: file.id))
        } actions: {
            SymbolButton(help: appearance.string("stash.media.finder"), glyph: .folder) { MediaActions.reveal(file) }
            SymbolButton(help: appearance.string("stash.media.open"), glyph: .expand) { MediaActions.open(file, media: media) }
        }
    }
}

struct MediaFileDetail: View {
    let media: MediaFolderState
    let file: MediaFile
    @Environment(\.appearance) private var appearance
    @State private var tags = ""
    @State private var customer = ""
    @State private var project = ""
    @State private var note = ""

    private var stored: MediaFields { media.fields(of: file.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            picture
                .padding(.horizontal, Raster.listInset)
                .padding(.top, Raster.contentTop)
            if file.cloud {
                BlockNotice(kind: .warning, title: appearance.text("stash.media.cloud"), text: appearance.text("stash.media.cloud.text")) {
                    TextButton(label: appearance.text("stash.media.download"), kind: .neutral) { media.fetch(file.id) }
                }
                .padding(.top, Raster.listInset)
            }
            FactGrid(items: facts)
            SectionHead(text: appearance.text("stash.media.fields"))
                .padding(.horizontal, Raster.listInset)
            fields
            BlockNote(text: Text(verbatim: sidecarNote))
                .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                .padding(.vertical, CGFloat(Tokens.Spacing.step8))
        }
        .onAppear(perform: reset)
        .onDisappear(perform: commit)
        .onChange(of: stored) { reset() }
    }

    @ViewBuilder
    private var picture: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row), style: .continuous)
        Group {
            if file.cloud {
                MediaThumbnail(file: file, side: Tokens.Size.mediaPreviewHeight) { image in
                    PictureTile(image: image, glyph: MediaText.glyph(file.kind), title: Text(verbatim: file.name),
                                badge: appearance.text("stash.media.cloud"), faint: true)
                }
            } else {
                MediaPreview(url: file.url, stamp: file.stamp)
                    .frame(height: CGFloat(Tokens.Size.mediaPreviewHeight))
                    .background(shape.fill(appearance.color(\.well)))
                    .clipShape(shape)
            }
        }
        .frame(maxWidth: .infinity)
        .onDrag { MediaActions.drag(file) }
    }

    private var facts: [FactGridItem] {
        let values: [(String, String)] = [
            ("stash.media.fact.kind", appearance.string(file.kind.key)),
            ("stash.media.fact.size", file.size.map(Format.bytes) ?? ""),
            ("stash.media.fact.pixels", MediaText.pixels(file.facts, appearance: appearance)),
            ("stash.media.fact.captured", MediaText.moment(file.facts?.captured, appearance: appearance)),
            ("stash.media.fact.location", MediaText.location(file.facts)),
            ("stash.media.fact.pages", file.facts?.pages.map(Format.number) ?? ""),
            ("stash.media.fact.duration", MediaText.duration(file.facts?.duration)),
            ("stash.media.fact.created", MediaText.moment(file.created, appearance: appearance)),
            ("stash.media.fact.modified", MediaText.moment(file.modified, appearance: appearance)),
            ("stash.media.fact.folder", file.folder),
        ]
        return values.filter { !$0.1.isEmpty }.map { key, value in
            FactGridItem(id: key, label: appearance.text(key), value: Text(verbatim: value))
        }
    }

    @ViewBuilder
    private var fields: some View {
        FieldRow(label: appearance.text(MediaField.tags.key), sub: appearance.text("stash.media.field.tags.prompt")) {
            ValueField(text: $tags, labelKey: MediaField.tags.key) { commit() }
        }
        FieldRow(label: appearance.text(MediaField.customer.key)) {
            ValueField(text: $customer, labelKey: MediaField.customer.key) { commit() }
        }
        FieldRow(label: appearance.text(MediaField.project.key)) {
            ValueField(text: $project, labelKey: MediaField.project.key) { commit() }
        }
        FieldRow(label: appearance.text(MediaField.rating.key)) {
            SegmentedControl(options: MediaFields.ratingRange.map { value in
                SegmentOption(id: value, label: value == 0 ? appearance.text("stash.media.rating.none") : Text(verbatim: String(value)))
            }, selection: Binding(get: { stored.rating }, set: { rating in
                var next = stored
                next.rating = rating
                media.change(file.id, to: next)
            }))
        }
        FieldRow(label: appearance.text(MediaField.note.key)) {
            ValueField(text: $note, labelKey: MediaField.note.key) { commit() }
        }
        if file.facts?.hasLocation == true, let latitude = file.facts?.latitude, let longitude = file.facts?.longitude {
            FieldRow(label: appearance.text("stash.media.fact.location"), sub: Text(verbatim: MediaText.location(file.facts))) {
                TextButton(label: appearance.text("stash.media.map"), kind: .neutral) { MediaDetailLane.map(latitude, longitude) }
            }
        }
    }

    private var sidecarNote: String {
        let name = media.folder.sidecar
        switch media.sidecarStatus {
        case .loaded: return appearance.format("stash.media.fields.where", name)
        case .cloud: return appearance.format("stash.media.fields.cloud", name)
        case .unreadable: return appearance.format("stash.media.fields.unreadable", name)
        }
    }

    private func reset() {
        let now = stored
        tags = now.tagsText
        customer = now.customer
        project = now.project
        note = now.note
    }

    private func commit() {
        let trim: (String) -> String = { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        media.change(file.id, to: MediaFields(tags: MediaFields.tags(from: tags), customer: trim(customer), project: trim(project),
                                              rating: stored.rating, note: trim(note)))
    }
}

extension MediaDetailLane {
    static func map(_ latitude: Double, _ longitude: Double) {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "maps.apple.com"
        parts.queryItems = [URLQueryItem(name: "ll", value: String(latitude) + "," + String(longitude))]
        if let url = parts.url { NSWorkspace.shared.open(url) }
    }
}

struct MediaOverviewCard: View {
    let media: MediaFolderState
    @Environment(\.appearance) private var appearance

    var body: some View {
        let listing = media.listing
        let column = GridItem(.adaptive(minimum: CGFloat(Tokens.Size.overviewTileMinWidthSmall)), spacing: Raster.listInset, alignment: .topLeading)
        VStack(alignment: .leading, spacing: 0) {
            LazyVGrid(columns: [column], alignment: .leading, spacing: Raster.listInset) {
                StatTile(value: Text(verbatim: Format.number(listing.total)), label: appearance.text("stash.media.overview.files")) { Glyph(.doc) }
                StatTile(value: Text(verbatim: Format.number(media.folders.count)), label: appearance.text("stash.media.overview.folders")) {
                    Glyph(.folder)
                }
                StatTile(value: Text(verbatim: Format.bytes(listing.bytes)), label: appearance.text("stash.media.overview.bytes")) { Glyph(.archive) }
                if listing.cloud > 0 {
                    StatTile(value: Text(verbatim: Format.number(listing.cloud)), label: appearance.text("stash.media.overview.cloud")) {
                        Glyph(.save)
                    }
                }
                ForEach(MediaKind.allCases.filter { (listing.kinds[$0] ?? 0) > 0 }) { kind in
                    StatTile(value: Text(verbatim: Format.number(listing.kinds[kind] ?? 0)), label: appearance.text(kind.key)) {
                        Glyph(MediaText.glyph(kind))
                    }
                }
            }
            .padding(.horizontal, Raster.listInset)
            .padding(.top, Raster.contentTop)
            if media.scanning {
                BlockNote(text: appearance.text("stash.media.overview.reading"))
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                    .padding(.vertical, CGFloat(Tokens.Spacing.step8))
            }
            BlockNote(text: Text(verbatim: media.folder.path))
                .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                .padding(.vertical, CGFloat(Tokens.Spacing.step8))
        }
    }
}

struct MediaPreview: NSViewRepresentable {
    let url: URL
    let stamp: String

    final class Coordinator {
        var shown: String?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let holder = NSView()
        if let preview = QLPreviewView(frame: .zero, style: .normal) {
            preview.autoresizingMask = [.width, .height]
            preview.shouldCloseWithWindow = false
            holder.addSubview(preview)
        }
        return holder
    }

    func updateNSView(_ view: NSView, context: Context) {
        guard context.coordinator.shown != stamp, let preview = view.subviews.first as? QLPreviewView else { return }
        preview.frame = view.bounds
        preview.previewItem = url as NSURL
        preview.refreshPreviewItem()
        context.coordinator.shown = stamp
    }

    static func dismantleNSView(_ view: NSView, coordinator: Coordinator) {
        (view.subviews.first as? QLPreviewView)?.close()
    }
}
