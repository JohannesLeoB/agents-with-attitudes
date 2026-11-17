import AppKit
import Chrome
import Core
import Design
import QuickLook
import Shell
import Stash
import SwiftUI

struct MediaGridLane: View {
    let media: MediaFolderState
    let reconnect: (URL) -> Void
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @State private var scrolled = false
    @State private var arrange = AnchorBox()
    @State private var window = SheetValues.listWindow
    @State private var preview: URL?

    private var title: String {
        guard let folder = media.query.folder else { return appearance.string("stash.media.all") }
        return folder.split(separator: Character(MediaListEngine.separator)).last.map(String.init) ?? folder
    }

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                head(width: proxy.size.width)
                content
            }
            .readsScrollEdge($scrolled)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .quickLookPreview($preview, in: previewed)
        .onChange(of: preview) { _, url in follow(url) }
        .onChange(of: media.query) { window = SheetValues.listWindow }
        .onChange(of: media.selected?.id) { _, _ in keepSelectionInWindow() }
        .eventMonitor(.keyDown) { sample in key(sample) }
    }

    private func head(width: Double) -> some View {
        let count = media.listing.shown.count
        return LaneHead(scrolled: scrolled, lane: .center, search: media.root == nil ? nil : search, filter: media.root == nil ? nil : arrangeTool,
                        view: media.root != nil && (RowsLayout.offered(width: width) || media.tiles) ? layoutTool : nil,
                        fold: desk.map { LaneFold(desk: $0, lane: .center, name: title) }) {
            HeaderTitle(text: Text(verbatim: title), count: count > 0 ? Format.number(count) : nil)
        }
    }

    private var search: HeadSearch {
        @Bindable var media = media
        return HeadSearch(query: $media.query.text, active: media.searching || !media.query.text.isEmpty,
                          placeholder: appearance.text("stash.media.search.placeholder"), labelKey: "stash.media.search.label",
                          openHelp: appearance.string("stash.media.search.open"), closeHelp: appearance.string("stash.media.search.close"),
                          toggle: {
                              if media.searching || !media.query.text.isEmpty {
                                  media.searching = false
                                  media.query.text = ""
                              } else {
                                  media.searching = true
                              }
                          },
                          submit: {})
    }

    private var arrangeTool: HeadTool {
        let narrowed = !media.query.kinds.isEmpty || media.query.sort != .name
        return HeadTool(help: appearance.string("stash.media.arrange"), glyph: .filter, selected: narrowed, anchor: arrange) {
            arrange.showMenu(arrangeEntries)
        }
    }

    private var arrangeEntries: [MenuEntry] {
        let check = appearance.text(SettingsKeys.menuCheck)
        let kinds = media.query.kinds
        var entries: [MenuEntry] = [.head(id: "kind", label: appearance.text("stash.media.arrange.kind"))]
        entries.append(.row(MenuItem(id: "kind.all", label: appearance.text("stash.media.arrange.allKinds"), check: kinds.isEmpty ? check : nil) {
            media.query.kinds = []
        }))
        entries += MediaKind.allCases.map { kind in
            let count = media.listing.kinds[kind] ?? 0
            return .row(MenuItem(id: "kind." + kind.rawValue, label: appearance.text(kind.key),
                                 meta: count > 0 ? Text(verbatim: Format.number(count)) : nil, check: kinds.contains(kind) ? check : nil) {
                if kinds.contains(kind) { media.query.kinds.remove(kind) } else { media.query.kinds.insert(kind) }
            })
        }
        entries += [.separator(id: "between"), .head(id: "sort", label: appearance.text("stash.media.arrange.sort"))]
        entries += MediaSort.allCases.map { sort in
            .row(MenuItem(id: "sort." + sort.rawValue, label: appearance.text(sort.key), check: media.query.sort == sort ? check : nil) {
                media.query.sort = sort
            })
        }
        return entries
    }

    private var layoutTool: HeadTool {
        HeadTool.layout(media.tiles ? .tiles : .rows,
                        help: appearance.string(media.tiles ? "stash.media.layout.rows" : "stash.media.layout.tiles")) {
            media.tiles.toggle()
        }
    }

    @ViewBuilder
    private var content: some View {
        if media.unreachable {
            ContentPlaceholder(kind: .failed, title: appearance.text("stash.media.unreachable.title"),
                               text: Text(verbatim: appearance.format("stash.media.unreachable.text", media.folder.path))) {
                Glyph(.alert)
            } action: {
                HStack(spacing: Raster.gap) {
                    TextButton(label: appearance.text("stash.media.retry"), kind: .neutral) { media.retry() }
                    TextButton(label: appearance.text("stash.media.reconnect"), kind: .neutral) { if let url = MediaFolderPicker.pick(appearance) { reconnect(url) } }
                }
            }
        } else if media.listing.total == 0 && !media.listed {
            ContentPlaceholder(loading: appearance.text("stash.media.loading"))
        } else if media.listing.total == 0 {
            ContentPlaceholder(kind: .empty, text: appearance.text("stash.media.empty")) {
                Glyph(.folder)
            } action: {
                EmptyView()
            }
        } else if media.listing.shown.isEmpty {
            ContentPlaceholder(kind: .noResults, text: appearance.text("stash.media.noResults")) {
                Glyph(.search)
            } action: {
                TextButton(label: appearance.text("stash.media.noResults.act"), kind: .neutral) {
                    media.searching = false
                    media.query = MediaQuery(folder: media.query.folder, sort: media.query.sort)
                }
            }
        } else {
            list
        }
    }

    private var list: some View {
        let shown = media.listing.shown
        let grouped = media.query.folder.map { folder in shown.contains { $0.folder != folder } } ?? true
        return RowsOrTiles(items: shown, layout: media.tiles ? .tiles : .rows,
                           window: RowsWindow(shown: window, rowEstimate: Tokens.Size.mediaRowEstimate, tileEstimate: Tokens.Size.mediaTileEstimate) {
                               window += SheetValues.listWindowStep
                           }) { file in
            MediaRow(media: media, file: file, showsFolder: grouped, choose: { choose(file) }, open: { open(file) })
        } tile: { file in
            MediaTile(media: media, file: file, choose: { choose(file) }, open: { open(file) })
        }
        .id(media.query.folder ?? "")
    }

    private var previewed: [URL] {
        Array(media.listing.shown.prefix(window).map(\.url))
    }

    private func choose(_ file: MediaFile) {
        media.select(file.id)
        desk?.reveal(.trailing)
    }

    private func open(_ file: MediaFile) {
        media.select(file.id)
        MediaActions.open(file, media: media)
    }

    private func follow(_ url: URL?) {
        guard let url, let file = media.listing.shown.first(where: { $0.url == url }), media.selected?.id != file.id else { return }
        media.select(file.id)
    }

    private func keepSelectionInWindow() {
        guard let id = media.selected?.id, let at = media.listing.shown.firstIndex(where: { $0.id == id }), at >= window else { return }
        window = at + SheetValues.listWindowStep
    }

    private func key(_ sample: EventSample) -> Bool {
        let event = sample.event
        guard sample.local != nil, media.root != nil, event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
              !(event.window?.firstResponder is NSText) else { return false }
        switch event.specialKey {
        case .upArrow?, .leftArrow?:
            media.step(-1)
            return true
        case .downArrow?, .rightArrow?:
            media.step(1)
            return true
        default:
            break
        }
        guard event.charactersIgnoringModifiers == MediaActions.previewKey, let file = media.selected else { return false }
        if event.isARepeat { return true }
        if preview != nil {
            preview = nil
        } else {
            media.fetch(file.id)
            preview = file.url
        }
        return true
    }
}

struct MediaRow: View {
    @Environment(\.appearance) private var appearance
    let media: MediaFolderState
    let file: MediaFile
    let showsFolder: Bool
    let choose: () -> Void
    let open: () -> Void

    var body: some View {
        let selected = media.selected?.id == file.id
        let tone = InkSet.of(selected)
        let meta = MediaText.meta(file, appearance: appearance)
        RichRow(selected: selected, separated: !selected) {
            MediaThumbnail(file: file, side: Double(Raster.mark)) { image in
                PictureMark(image: image, glyph: MediaText.glyph(file.kind), faint: file.cloud, inverted: selected)
            }
        } title: {
            Text(verbatim: file.name)
                .designText(file.cloud ? tone.tertiary : tone.primary, size: Tokens.TextSize.body, weight: .medium)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(Text(verbatim: file.id))
        } meta: {
            Text(verbatim: MediaText.date(file.modified, appearance: appearance))
                .designText(tone.tertiary, size: Tokens.TextSize.small)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        } lines: {
            Text(verbatim: [showsFolder ? file.folder : "", meta].filter { !$0.isEmpty }.joined(separator: " \u{00B7} "))
                .designText(tone.secondary, size: Tokens.TextSize.small)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(height: Raster.line, alignment: .leading)
        } actions: {
            RowActions {
                RowAction(help: appearance.string("stash.media.finder"), glyph: .folder) { MediaActions.reveal(file) }
                RowAction(help: appearance.string("stash.media.open"), glyph: .expand, action: open)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)))
        .onTapGesture(perform: choose)
        .simultaneousGesture(TapGesture(count: 2).onEnded(open))
        .onDrag { MediaActions.drag(file) }
        .overlay {
            RightClickOverlay { point in
                choose()
                MenuPanel.shared.show(entries: MediaActions.menu(file, media: media, appearance: appearance), anchor: .point(point),
                                      window: NSApp.keyWindow)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { choose() }
    }
}

struct MediaTile: View {
    @Environment(\.appearance) private var appearance
    let media: MediaFolderState
    let file: MediaFile
    let choose: () -> Void
    let open: () -> Void

    var body: some View {
        MediaThumbnail(file: file, side: Tokens.Size.mediaTileThumbnail) { image in
            PictureTile(image: image, glyph: MediaText.glyph(file.kind), title: Text(verbatim: file.name),
                        meta: Text(verbatim: MediaText.meta(file, appearance: appearance)),
                        badge: file.cloud ? appearance.text("stash.media.cloud") : nil, selected: media.selected?.id == file.id, faint: file.cloud)
        }
        .help(Text(verbatim: file.id))
        .onTapGesture(perform: choose)
        .simultaneousGesture(TapGesture(count: 2).onEnded(open))
        .onDrag { MediaActions.drag(file) }
        .overlay {
            RightClickOverlay { point in
                choose()
                MenuPanel.shared.show(entries: MediaActions.menu(file, media: media, appearance: appearance), anchor: .point(point),
                                      window: NSApp.keyWindow)
            }
        }
        .accessibilityAction { choose() }
    }
}

struct MediaThumbnail<Content: View>: View {
    @Environment(\.displayScale) private var scale
    let file: MediaFile
    let side: Double
    let content: (NSImage?) -> Content
    @State private var image: NSImage?

    init(file: MediaFile, side: Double, @ViewBuilder content: @escaping (NSImage?) -> Content) {
        self.file = file
        self.side = side
        self.content = content
    }

    var body: some View {
        content(image ?? ThumbnailStore.shared.cached(file, side: side))
            .task(id: file.stamp) {
                image = await ThumbnailStore.shared.image(file, side: side, scale: Double(scale))
            }
    }
}

@MainActor
enum MediaActions {
    static let previewKey = " "

    static func reveal(_ file: MediaFile) {
        NSWorkspace.shared.activateFileViewerSelecting([file.url])
    }

    static func open(_ file: MediaFile, media: MediaFolderState) {
        media.fetch(file.id)
        NSWorkspace.shared.open(file.url)
    }

    static func drag(_ file: MediaFile) -> NSItemProvider {
        let provider = NSItemProvider(object: file.url as NSURL)
        provider.suggestedName = file.name
        return provider
    }

    static func menu(_ file: MediaFile, media: MediaFolderState, appearance: Appearance) -> [MenuEntry] {
        var entries: [MenuEntry] = [
            .row(MenuItem(id: "open", label: appearance.text("stash.media.open")) { open(file, media: media) }),
            .row(MenuItem(id: "finder", label: appearance.text("stash.media.finder")) { reveal(file) }),
        ]
        if file.cloud {
            entries.append(.row(MenuItem(id: "download", label: appearance.text("stash.media.download")) { media.fetch(file.id) }))
        }
        return entries
    }
}
