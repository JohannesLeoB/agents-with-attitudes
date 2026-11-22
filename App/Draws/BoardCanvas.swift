import AppKit
import Chrome
import Core
import Design
import Draws
import SwiftUI
import UniformTypeIdentifiers

/// The moodboard pages as sheets on the desk: select, move, resize and crop pictures, write on the page, drop files onto it.
struct BoardCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let images: BoardImages
    let company: String
    @Bindable var desk: SurfaceDesk
    @State private var grip: Grip?
    @State private var grabbed: SurfaceFrame?
    @State private var picked = false
    @State private var dropping = false
    @State private var writing: Writing?
    @State private var text = ""
    @FocusState private var typing: Bool
    @FocusState private var focused: Bool

    /// Text written straight on the page, in the page's own type: placeholders of a master field, the caption of a picture,
    /// or the raw text of a field while its master is edited.
    private struct Writing: Equatable {
        let id: String
        let frame: CGRect
        let font: Font
        let align: TextAlignment
        let keys: [String]
        var piece: String? = nil
        var field: String? = nil
    }

    private enum Grip {
        case move(id: String, x: Double, y: Double)
        case size(id: String, width: Double, height: Double?)
        case crop(id: String, x: Double, y: Double)
        case field(id: String, x: Double, y: Double)
    }

    private struct Sheet: Identifiable {
        let index: Int
        let page: BoardPage?
        var id: String { page?.id ?? "cover" }
    }

    var body: some View {
        let setup = draws.boardSetup
        let active = Self.active(draws)
        DrawingSurface(frame: $desk.surface) { frame in
            let pinned = stacked(frame)
            ForEach(sheets) { sheet in
                let box = Self.box(draws, sheet.index)
                if desk.visible(box) || pinned[sheet.index] != nil {
                    let corner = pinned[sheet.index] ?? frame.view(box.origin)
                    let mine = sheet.index == active
                    BoardSheet(draws: draws, images: images, page: sheet.page, selected: mine ? draws.selection : nil, company: company,
                               hiding: mine ? writing?.id : nil)
                        .scaleEffect(frame.scale, anchor: .topLeading)
                        .frame(width: setup.width * frame.scale, height: setup.height * frame.scale, alignment: .topLeading)
                        .shadowLayers(\.dragImage, shown: true)
                        .rotationEffect(.radians(frame.angle), anchor: .topLeading)
                        .offset(x: corner.x, y: corner.y)
                        .allowsHitTesting(false)
                    if pinned[sheet.index] == nil {
                        let foot = frame.view(CGPoint(x: box.minX, y: box.maxY + Tokens.Spacing.step4 / frame.scale))
                        name(sheet, active: mine)
                            .rotationEffect(.radians(frame.angle), anchor: .topLeading)
                            .offset(x: foot.x, y: foot.y)
                            .allowsHitTesting(false)
                    }
                }
            }
            if let spot = selectedSpot {
                handle(spot.frame, frame: frame)
            }
            if draws.editingMaster == nil, draws.shownPage?.pieces.isEmpty ?? false {
                let box = Self.box(draws, active)
                let corner = frame.view(box.origin)
                ContentPlaceholder(kind: .empty, text: appearance.text("draws.board.hint"), glyph: { EmptyView() }, action: { EmptyView() })
                    .frame(width: box.width * frame.scale, height: box.height * frame.scale)
                    .rotationEffect(.radians(frame.angle), anchor: .topLeading)
                    .offset(x: corner.x, y: corner.y)
                    .allowsHitTesting(false)
            }
            Color.clear
                .contentShape(Rectangle())
                .gesture(pointer(frame))
                .simultaneousGesture(SpatialTapGesture(count: 2).onEnded { value in
                    pick(value.location, frame: frame)
                    open(at: page(value.location, frame: frame), scale: frame.scale)
                })
                .overlay {
                    RightClickOverlay(local: { screen, point in
                        pick(point, frame: frame)
                        menu(at: page(point, frame: frame), screen: screen, scale: frame.scale)
                    })
                }
            if let writing {
                writer(writing, frame: frame)
            }
        }
        .overlay {
            if dropping {
                RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).strokeBorder(appearance.color(\.focus), lineWidth: CGFloat(Tokens.Size.segmentStroke))
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            desk.size = size
            guard !desk.fitted, size.width > 0 else { return }
            desk.fitted = true
            desk.fit(Self.box(draws, Self.active(draws)))
        }
        .onChange(of: draws.boardPage) { _, _ in
            guard !picked else { return picked = false }
            desk.reveal(Self.box(draws, Self.active(draws)))
        }
        .onChange(of: draws.editingMaster) { _, _ in desk.fit(Self.box(draws, Self.active(draws))) }
        .onChange(of: draws.board.pages.map(\.id)) { _, _ in desk.reveal(Self.box(draws, Self.active(draws))) }
        .onDrop(of: [.fileURL], isTargeted: $dropping) { providers, location in
            pick(location, frame: desk.surface)
            Task { @MainActor in draws.addPictures(await Self.urls(providers)) }
            return true
        }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(characters: CharacterSet(charactersIn: "+=-01")) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            switch press.characters {
            case "0": desk.fit(press.modifiers.contains(.option) ? Self.all(draws) : Self.box(draws, Self.active(draws)))
            case "1": desk.actual(Self.box(draws, Self.active(draws)))
            case "-": desk.zoom(by: 1 / Tokens.Scale.drawingButton)
            default: desk.zoom(by: Tokens.Scale.drawingButton)
            }
            return .handled
        }
        .onKeyPress(.delete) {
            guard let id = draws.selection else { return .ignored }
            if ownField(id) != nil {
                draws.removeField(id)
            } else if selectedSpot != nil {
                draws.removePiece(id)
            } else {
                return .ignored
            }
            return .handled
        }
        .onKeyPress(.leftArrow, phases: .down) { nudge($0, dx: -1, dy: 0) }
        .onKeyPress(.rightArrow, phases: .down) { nudge($0, dx: 1, dy: 0) }
        .onKeyPress(.upArrow, phases: .down) { nudge($0, dx: 0, dy: -1) }
        .onKeyPress(.downArrow, phases: .down) { nudge($0, dx: 0, dy: 1) }
        .onKeyPress(.return) {
            guard let id = draws.selection, let spot = selectedSpot, spot.piece.id == id else { return .ignored }
            write(spot)
            return .handled
        }
        .onKeyPress(.escape) {
            guard draws.selection != nil else { return .ignored }
            draws.selection = nil
            return .handled
        }
    }

    // MARK: Sheets

    /// The title page and every page; a master while it is edited.
    private var sheets: [Sheet] {
        guard draws.editingMaster == nil else { return [Sheet(index: 0, page: draws.shownPage)] }
        return [Sheet(index: 0, page: nil)] + draws.board.pages.enumerated().map { Sheet(index: $0.offset + 1, page: $0.element) }
    }

    /// Place of the page on show among the sheets.
    static func active(_ draws: DrawsState) -> Int {
        guard draws.editingMaster == nil, let id = draws.boardPage, let index = draws.board.pages.firstIndex(where: { $0.id == id }) else { return 0 }
        return index + 1
    }

    /// A sheet on the desk in page points; the sheets lie one below the other.
    static func box(_ draws: DrawsState, _ index: Int) -> CGRect {
        let setup = draws.boardSetup
        return CGRect(x: 0, y: Double(index) * (setup.height + Tokens.Size.sheetGap), width: setup.width, height: setup.height)
    }

    static func all(_ draws: DrawsState) -> CGRect {
        let count = draws.editingMaster == nil ? draws.board.pages.count + 1 : 1
        return box(draws, 0).union(box(draws, count - 1))
    }


    private func name(_ sheet: Sheet, active: Bool) -> some View {
        let label: Text
        if draws.editingMaster != nil {
            label = Text(verbatim: draws.editedMaster?.name ?? "")
        } else if let page = sheet.page {
            label = Text(verbatim: Format.join([String(draws.pageNumber(page.id)), page.heading], separator: " · "))
        } else {
            label = appearance.text("draws.board.cover")
        }
        return label
            .designText(active ? \.ink : \.inkTertiary, Tokens.TextStyle.caption)
            .lineLimit(1)
    }

    /// The sheet under a point in desk coordinates.
    private func sheet(at world: CGPoint) -> Int? {
        sheets.first { Self.box(draws, $0.index).contains(world) }?.index
    }

    /// Brings the page under the pointer forward, keeping the view where it is.
    /// Sheets scrolled past the top stay there like a stack of cards, an edge of each showing; the next sheet slides over them.
    /// Only while the view is not turned.
    private func stacked(_ frame: SurfaceFrame) -> [Int: CGPoint] {
        guard frame.angle == 0, draws.editingMaster == nil else { return [:] }
        let top = CGFloat(Tokens.Spacing.step12), peek = Tokens.Size.sheetPeek
        let gone = sheets.map(\.index).filter { frame.view(Self.box(draws, $0).origin).y < top }
        var spots: [Int: CGPoint] = [:]
        for (place, index) in gone.enumerated() {
            let step = max(0, place - (gone.count - Self.stackDepth))
            spots[index] = CGPoint(x: frame.view(Self.box(draws, index).origin).x, y: top + Double(step) * peek)
        }
        return spots
    }

    private static let stackDepth = 3

    /// The stacked sheet whose showing edge is under the point.
    private func stackedSheet(at point: CGPoint, frame: SurfaceFrame) -> Int? {
        let pinned = stacked(frame)
        let below = pinned.values.map(\.y).max().map { $0 + Tokens.Size.sheetPeek } ?? 0
        guard point.y < below else { return nil }
        return pinned.filter { $0.value.y <= point.y }.max { $0.value.y < $1.value.y }?.key
    }

    private func pick(_ point: CGPoint, frame: SurfaceFrame) {
        if let index = stackedSheet(at: point, frame: frame) {
            if index != Self.active(draws) {
                draws.boardPage = index == 0 ? nil : draws.board.pages[index - 1].id
                draws.selection = nil
            }
            return desk.reveal(Self.box(draws, index))
        }
        guard draws.editingMaster == nil, let index = sheet(at: frame.world(point)), index != Self.active(draws) else { return }
        picked = true
        draws.boardPage = index == 0 ? nil : draws.board.pages[index - 1].id
        draws.selection = nil
    }

    private var spots: [BoardLayout.Spot] {
        guard draws.editingMaster == nil else { return [] }
        return draws.shownPage.map { BoardLayout.placed($0, draws: draws, images: images) } ?? []
    }

    private var selectedSpot: BoardLayout.Spot? {
        spots.first { $0.piece.id == draws.selection }
    }

    private func handle(_ box: CGRect, frame: SurfaceFrame) -> some View {
        let size = CGFloat(Tokens.Spacing.step8)
        let sheet = Self.box(draws, Self.active(draws)).origin
        let corner = frame.view(CGPoint(x: sheet.x + box.maxX, y: sheet.y + box.maxY))
        return Rectangle()
            .fill(appearance.color(\.focus))
            .frame(width: size, height: size)
            .position(corner)
            .allowsHitTesting(false)
    }

    /// A point on the view in points of the page on show.
    private func page(_ point: CGPoint, frame: SurfaceFrame) -> CGPoint {
        let world = frame.world(point)
        let sheet = Self.box(draws, Self.active(draws)).origin
        return CGPoint(x: world.x - sheet.x, y: world.y - sheet.y)
    }

    private func hit(_ point: CGPoint, scale: Double) -> BoardLayout.Spot? {
        spots.reversed().first { $0.frame.insetBy(dx: -Tokens.Size.snapDistance / scale, dy: -Tokens.Size.snapDistance / scale).contains(point) }
    }

    /// Drags a picture or field of the page on show; a drag anywhere else moves the view.
    private func pointer(_ frame: SurfaceFrame) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                focused = true
                let start = page(value.startLocation, frame: frame)
                if grip == nil, grabbed == nil {
                    grip = take(start, scale: frame.scale)
                    if grip == nil { grabbed = frame }
                }
                guard hypot(value.translation.width, value.translation.height) >= Tokens.Size.dragStart else { return }
                if let grip {
                    let now = page(value.location, frame: frame)
                    follow(grip, by: CGSize(width: now.x - start.x, height: now.y - start.y))
                } else if let grabbed {
                    desk.surface = grabbed.moved(by: value.translation)
                }
            }
            .onEnded { value in
                defer {
                    grip = nil
                    grabbed = nil
                }
                guard hypot(value.translation.width, value.translation.height) < Tokens.Size.dragStart else { return }
                pick(value.location, frame: frame)
                let point = page(value.location, frame: frame)
                draws.selection = draws.editingMaster == nil ? hit(point, scale: frame.scale)?.piece.id : fieldHit(point, scale: frame.scale)?.id
            }
    }

    private func ownField(_ id: String) -> MasterField? {
        draws.editedMaster?.fields.first { $0.id == id }
    }

    private func fieldHit(_ point: CGPoint, scale: Double) -> MasterField? {
        let reach = Tokens.Size.snapDistance / scale
        return draws.editedMaster?.fields.reversed().first { field in
            CGRect(x: field.x, y: field.y, width: field.width, height: BoardLayout.height(field)).insetBy(dx: -reach, dy: -reach).contains(point)
        }
    }

    private func take(_ point: CGPoint, scale: Double) -> Grip? {
        if draws.editingMaster != nil {
            guard let field = fieldHit(point, scale: scale) else { return nil }
            draws.selection = field.id
            return .field(id: field.id, x: field.x, y: field.y)
        }
        guard let page = draws.shownPage else { return nil }
        let reach = Tokens.Size.snapDistance / scale
        if let spot = selectedSpot, page.isCollage, hypot(point.x - spot.frame.maxX, point.y - spot.frame.maxY) <= reach {
            return .size(id: spot.piece.id, width: spot.piece.width, height: spot.piece.height)
        }
        guard let spot = hit(point, scale: scale) else { return nil }
        draws.selection = spot.piece.id
        if NSEvent.modifierFlags.contains(.option) { return .crop(id: spot.piece.id, x: spot.piece.cropX, y: spot.piece.cropY) }
        guard page.isCollage else { return nil }
        draws.raisePiece(spot.piece.id)
        return .move(id: spot.piece.id, x: spot.piece.x, y: spot.piece.y)
    }

    private func follow(_ grip: Grip, by shift: CGSize) {
        let geometry = draws.boardGeometry
        let area = geometry.content
        switch grip {
        case .move(let id, let x, let y):
            draws.editPiece(id, key: "move") { piece in
                piece.x = geometry.snapped(x + shift.width / area.width)
                piece.y = geometry.snapped(y + shift.height / area.height)
            }
        case .size(let id, let width, let height):
            draws.editPiece(id, key: "size") { piece in
                piece.width = max(geometry.snapped(width + shift.width / area.width), 1 / max(geometry.setup.snapSteps, 1))
                if let height { piece.height = max(height + shift.height / area.height, 1 / max(geometry.setup.snapSteps, 1)) }
            }
        case .field(let id, let x, let y):
            draws.editField(id, key: "move") { field in
                field.x = (x + shift.width).rounded()
                field.y = (y + shift.height).rounded()
            }
        case .crop(let id, let x, let y):
            draws.editPiece(id, key: "crop") { piece in
                piece.cropX = min(max(x - shift.width / area.width, 0), 1)
                piece.cropY = min(max(y - shift.height / area.height, 0), 1)
            }
        }
    }

    private func open(at point: CGPoint, scale: Double) {
        if draws.editingMaster != nil {
            guard let field = fieldHit(point, scale: scale) else { return }
            draws.selection = field.id
            return begin(Writing(id: field.id, frame: box(field), font: MasterFieldText.font(field), align: align(field), keys: [], field: field.id),
                         text: field.text)
        }
        if let spot = spots.reversed().first(where: { $0.frame.union($0.caption).contains(point) }) {
            draws.selection = spot.piece.id
            return write(spot)
        }
        let page = draws.shownPage
        for field in (draws.master(of: page)?.fields ?? []).reversed() {
            let keys = draws.writableKeys(of: field)
            let reach = Tokens.Size.snapDistance / scale
            guard !keys.isEmpty, box(field).insetBy(dx: -reach, dy: -reach).contains(point) else { continue }
            return begin(Writing(id: field.id, frame: box(field), font: MasterFieldText.font(field), align: align(field), keys: keys),
                         text: keys.map { draws.text($0, on: page) }.joined(separator: "\n"))
        }
    }

    private func box(_ field: MasterField) -> CGRect {
        CGRect(x: field.x, y: field.y, width: field.width, height: max(BoardLayout.height(field), draws.boardSetup.captionLine))
    }

    private func align(_ field: MasterField) -> TextAlignment {
        field.align == .trailing ? .trailing : field.align == .center ? .center : .leading
    }

    private func begin(_ next: Writing, text: String) {
        self.text = text
        writing = next
    }

    /// Every command of the picture or master field under the pointer.
    private func menu(at point: CGPoint, screen: NSPoint, scale: Double) {
        var entries: [MenuEntry] = []
        if draws.editingMaster != nil {
            guard let field = fieldHit(point, scale: scale) else { return }
            draws.selection = field.id
            entries = [.row(MenuItem(id: "field.text", label: appearance.text("draws.menu.text")) { open(at: point, scale: scale) }),
                       .row(MenuItem(id: "field.placeholder", label: appearance.text("draws.menu.placeholder")) {
                           _ = MenuPanel.shared.show(entries: placeholders(field), anchor: .point(screen), window: NSApp.keyWindow, appearance: appearance)
                       }),
                       .separator(id: "field.end"),
                       .row(MenuItem(id: "field.remove", label: appearance.text("draws.menu.remove")) { draws.removeField(field.id) })]
        } else if let spot = spots.reversed().first(where: { $0.frame.union($0.caption).contains(point) }) {
            let piece = spot.piece
            draws.selection = piece.id
            entries = [.row(MenuItem(id: "piece.label", label: appearance.text("draws.menu.label")) { write(spot) }),
                       .row(MenuItem(id: "piece.front", label: appearance.text("draws.menu.front")) { draws.raisePiece(piece.id) }),
                       .row(MenuItem(id: "piece.material", label: appearance.text("draws.menu.material")) {
                           _ = MenuPanel.shared.show(entries: materials(piece), anchor: .point(screen), window: NSApp.keyWindow, appearance: appearance)
                       }),
                       .separator(id: "piece.shape"),
                       .row(MenuItem(id: "piece.turn", label: appearance.text("draws.menu.turn")) { draws.editPiece(piece.id) { $0.turn = ($0.turn + 90) % 360 } }),
                       .row(MenuItem(id: "piece.mirror", label: appearance.text("draws.board.mirror"), checked: piece.mirrored) {
                           draws.editPiece(piece.id) { $0.mirrored.toggle() }
                       }),
                       .row(MenuItem(id: "piece.outline", label: appearance.text("draws.board.outline"), checked: piece.outline) {
                           draws.editPiece(piece.id) { $0.outline.toggle() }
                       }),
                       .separator(id: "piece.end"),
                       .row(MenuItem(id: "piece.remove", label: appearance.text("draws.menu.remove")) { draws.removePiece(piece.id) })]
        }
        guard !entries.isEmpty else { return }
        _ = MenuPanel.shared.show(entries: entries, anchor: .point(screen), window: NSApp.keyWindow, appearance: appearance)
    }

    /// Hands a picture to the configurator: its caption becomes the material of the chosen part.
    private func materials(_ piece: BoardPiece) -> [MenuEntry] {
        let name = Format.join(piece.lines, separator: " ")
        return MaterialPart.allCases.map { part in
            .row(MenuItem(id: "material." + part.rawValue, label: appearance.text(part.key)) {
                draws.choose(part, material: name.isEmpty ? nil : name)
            })
        }
    }

    /// Values a master field can carry, each added to the end of its text.
    private func placeholders(_ field: MasterField) -> [MenuEntry] {
        DrawsState.placeholderKeys.map { key in
            .row(MenuItem(id: "placeholder." + key, label: appearance.text("draws.board.field." + key)) {
                draws.editField(field.id) { $0.text = Format.join([$0.text, "{" + key + "}"], separator: " ") }
            })
        }
    }

    /// Arrow keys move the chosen field or collage picture by a point, with ⇧ by ten.
    private func nudge(_ press: KeyPress, dx: Double, dy: Double) -> KeyPress.Result {
        guard writing == nil, let id = draws.selection else { return .ignored }
        let step = press.modifiers.contains(.shift) ? 10.0 : 1.0
        if ownField(id) != nil {
            draws.editField(id, key: "nudge") { $0.x += dx * step; $0.y += dy * step }
            return .handled
        }
        guard let page = draws.shownPage, page.isCollage, page.pieces.contains(where: { $0.id == id }) else { return .ignored }
        let area = draws.boardGeometry.content
        draws.editPiece(id, key: "nudge") { piece in
            piece.x = min(max(piece.x + dx * step / area.width, 0), 1)
            piece.y = min(max(piece.y + dy * step / area.height, 0), 1)
        }
        return .handled
    }

    private func write(_ spot: BoardLayout.Spot) {
        let setup = draws.boardSetup
        let lines = (0..<setup.lines).map { spot.piece.line($0) }
        begin(Writing(id: spot.piece.id, frame: CGRect(x: spot.caption.minX, y: spot.caption.minY, width: max(spot.caption.width, spot.frame.width),
                                                        height: spot.caption.height),
                      font: .system(size: setup.captionSize, design: .monospaced), align: spot.leading ? .leading : .trailing,
                      keys: Array(repeating: "", count: setup.lines), piece: spot.piece.id),
              text: lines.reversed().drop { $0.isEmpty }.reversed().joined(separator: "\n"))
    }

    /// Takes what was written: one line per placeholder or caption line, a master field keeps its text as is.
    private func keep() {
        guard let writing else { return }
        self.writing = nil
        focused = true
        if let field = writing.field {
            return draws.editField(field) { $0.text = text.trimmingCharacters(in: .whitespacesAndNewlines) }
        }
        var lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        if lines.count > writing.keys.count, !writing.keys.isEmpty {
            lines = Array(lines.prefix(writing.keys.count - 1)) + [lines.dropFirst(writing.keys.count - 1).joined(separator: " ")]
        }
        if let piece = writing.piece {
            draws.editPiece(piece) { $0.lines = lines }
        } else {
            let values = writing.keys.enumerated().map { ($1, lines.indices.contains($0) ? lines[$0] : "") }
            draws.write(Dictionary(uniqueKeysWithValues: values), on: draws.shownPage)
        }
    }

    /// The text field sits exactly on the written text, in the same type and size, so writing happens on the page itself.
    private func writer(_ writing: Writing, frame: SurfaceFrame) -> some View {
        let sheet = Self.box(draws, Self.active(draws)).origin
        let corner = frame.view(CGPoint(x: sheet.x + writing.frame.minX, y: sheet.y + writing.frame.minY))
        let scale = frame.scale
        return TextField(text: $text, axis: .vertical) { EmptyView() }
            .textFieldStyle(.plain)
            .font(writing.font)
            .multilineTextAlignment(writing.align)
            .foregroundStyle(SheetDrawing.paper.color(\.sheetInk))
            .frame(width: writing.frame.width, alignment: writing.align == .trailing ? .trailing : writing.align == .center ? .center : .leading)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: writing.frame.width * scale, alignment: .topLeading)
            .rotationEffect(.radians(frame.angle), anchor: .topLeading)
            .offset(x: corner.x, y: corner.y)
            .focused($typing)
            .onSubmit {
                let lines = text.components(separatedBy: "\n").count
                if writing.field == nil, lines < writing.keys.count { text += "\n" } else { keep() }
            }
            .onAppear { typing = true }
            .onExitCommand {
                self.writing = nil
                focused = true
            }
            .onChange(of: typing) { _, now in if !now, self.writing == writing { keep() } }
    }

    static func urls(_ providers: [NSItemProvider]) async -> [URL] {
        var found: [URL] = []
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            let url: URL? = await withCheckedContinuation { done in
                _ = provider.loadObject(ofClass: URL.self) { url, _ in done.resume(returning: url) }
            }
            if let url, let type = UTType(filenameExtension: url.pathExtension), type.conforms(to: .image) { found.append(url) }
        }
        return found
    }
}
