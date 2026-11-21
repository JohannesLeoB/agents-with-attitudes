import AppKit
import Chrome
import Core
import Design
import Draws
import SwiftUI
import UniformTypeIdentifiers

/// The moodboard page on the desk: select, move, resize and crop pictures, drop files onto it.
struct BoardCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let images: BoardImages
    let company: String
    @State private var grip: Grip?
    @State private var dropping = false
    @State private var writing: Writing?
    @State private var texts: [String] = []
    @FocusState private var line0: Bool
    @FocusState private var line1: Bool
    @FocusState private var line2: Bool
    @FocusState private var focused: Bool

    /// What is being written in place: placeholders of a master field, or the caption of a picture.
    private struct Writing: Equatable {
        let frame: CGRect
        let keys: [String]
        let piece: String?
        var field: String? = nil
    }

    private enum Grip {
        case move(id: String, x: Double, y: Double)
        case size(id: String, width: Double, height: Double?)
        case crop(id: String, x: Double, y: Double)
        case field(id: String, x: Double, y: Double)
    }

    var body: some View {
        let setup = draws.boardSetup
        DotCanvas {
            GeometryReader { space in
                let inset = CGFloat(Tokens.Spacing.step32)
                let scale = max(Tokens.Scale.drawingMin, min((space.size.width - inset * 2) / setup.width, (space.size.height - inset * 2) / setup.height))
                let origin = CGPoint(x: (space.size.width - setup.width * scale) / 2, y: (space.size.height - setup.height * scale) / 2)
                ZStack(alignment: .topLeading) {
                    BoardSheet(draws: draws, images: images, page: draws.shownPage, selected: draws.selection, company: company)
                        .scaleEffect(scale, anchor: .topLeading)
                        .frame(width: setup.width * scale, height: setup.height * scale, alignment: .topLeading)
                        .shadowLayers(\.dragImage, shown: true)
                        .offset(x: origin.x, y: origin.y)
                        .allowsHitTesting(false)
                    if let spot = selectedSpot {
                        handle(spot.frame, scale: scale, origin: origin)
                    }
                    if draws.editingMaster == nil, draws.shownPage?.pieces.isEmpty ?? false {
                        ContentPlaceholder(kind: .empty, text: appearance.text("draws.board.hint"), glyph: { EmptyView() }, action: { EmptyView() })
                            .allowsHitTesting(false)
                    }
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(pointer(scale: scale, origin: origin))
                        .simultaneousGesture(SpatialTapGesture(count: 2).onEnded { value in
                            open(at: page(value.location, scale: scale, origin: origin), scale: scale)
                        })
                    if let writing {
                        writer(writing, scale: scale, origin: origin)
                    }
                }
            }
        }
        .overlay {
            if dropping {
                RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).strokeBorder(appearance.color(\.focus), lineWidth: CGFloat(Tokens.Size.segmentStroke))
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $dropping) { providers in
            Task { @MainActor in draws.addPictures(await Self.urls(providers)) }
            return true
        }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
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

    private var spots: [BoardLayout.Spot] {
        guard draws.editingMaster == nil else { return [] }
        return draws.shownPage.map { BoardLayout.placed($0, draws: draws, images: images) } ?? []
    }

    private var selectedSpot: BoardLayout.Spot? {
        spots.first { $0.piece.id == draws.selection }
    }

    private func handle(_ frame: CGRect, scale: Double, origin: CGPoint) -> some View {
        let size = CGFloat(Tokens.Spacing.step8)
        return Rectangle()
            .fill(appearance.color(\.focus))
            .frame(width: size, height: size)
            .position(x: origin.x + frame.maxX * scale, y: origin.y + frame.maxY * scale)
            .allowsHitTesting(false)
    }

    private func page(_ point: CGPoint, scale: Double, origin: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - origin.x) / scale, y: (point.y - origin.y) / scale)
    }

    private func hit(_ point: CGPoint, scale: Double) -> BoardLayout.Spot? {
        spots.reversed().first { $0.frame.insetBy(dx: -Tokens.Size.snapDistance / scale, dy: -Tokens.Size.snapDistance / scale).contains(point) }
    }

    private func pointer(scale: Double, origin: CGPoint) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                focused = true
                let start = page(value.startLocation, scale: scale, origin: origin)
                let now = page(value.location, scale: scale, origin: origin)
                if grip == nil { grip = take(start, scale: scale) }
                guard hypot(value.translation.width, value.translation.height) >= Tokens.Size.dragStart, let grip else { return }
                follow(grip, by: CGSize(width: now.x - start.x, height: now.y - start.y))
            }
            .onEnded { value in
                defer { grip = nil }
                guard hypot(value.translation.width, value.translation.height) < Tokens.Size.dragStart else { return }
                let point = page(value.location, scale: scale, origin: origin)
                draws.selection = draws.editingMaster == nil ? hit(point, scale: scale)?.piece.id : fieldHit(point, scale: scale)?.id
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
            texts = [field.text.replacingOccurrences(of: "\n", with: "\\n")]
            writing = Writing(frame: CGRect(x: field.x, y: field.y, width: field.width, height: BoardLayout.height(field)),
                              keys: ["draws.board.master.text"], piece: nil, field: field.id)
            return
        }
        if let spot = spots.reversed().first(where: { $0.frame.union($0.caption).contains(point) }) {
            draws.selection = spot.piece.id
            return write(spot)
        }
        let page = draws.shownPage
        let size = draws.boardSetup
        for field in (draws.master(of: page)?.fields ?? []).reversed() {
            let keys = draws.writableKeys(of: field)
            let lines = Double(max(1, field.text.components(separatedBy: "\n").count))
            let box = CGRect(x: field.x, y: field.y, width: field.width, height: max(field.size * Tokens.LineHeight.title * lines, size.captionLine))
            guard !keys.isEmpty, box.insetBy(dx: -Tokens.Size.snapDistance / scale, dy: -Tokens.Size.snapDistance / scale).contains(point) else { continue }
            texts = keys.map { draws.text($0, on: page) }
            writing = Writing(frame: box, keys: keys, piece: nil)
            return
        }
    }

    private func write(_ spot: BoardLayout.Spot) {
        let count = draws.boardSetup.lines
        texts = (0..<count).map { spot.piece.line($0) }
        writing = Writing(frame: CGRect(x: spot.caption.minX, y: spot.caption.minY, width: max(spot.caption.width, spot.frame.width), height: spot.caption.height),
                          keys: Self.lineKeys.prefix(count).map { $0 }, piece: spot.piece.id)
    }

    private static let lineKeys = ["draws.board.line.use", "draws.board.line.product", "draws.board.line.material"]

    private func keep() {
        guard let writing else { return }
        let kept = texts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        if let field = writing.field {
            draws.editField(field) { $0.text = (kept.first ?? "").replacingOccurrences(of: "\\n", with: "\n") }
        } else if let piece = writing.piece {
            draws.editPiece(piece) { $0.lines = kept }
        } else {
            draws.write(Dictionary(uniqueKeysWithValues: zip(writing.keys, kept)), on: draws.shownPage)
        }
        self.writing = nil
        focused = true
    }

    private func writer(_ writing: Writing, scale: Double, origin: CGPoint) -> some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
            ForEach(writing.keys.indices, id: \.self) { index in
                let key = writing.keys[index]
                InputField(text: Binding(get: { texts.indices.contains(index) ? texts[index] : "" }, set: { value in
                    if texts.indices.contains(index) { texts[index] = value }
                }), placeholder: appearance.text(writing.piece == nil && writing.field == nil ? "draws.board.field." + key : key), labelKey: key, focus: line(index))
                    .onSubmit {
                        if index + 1 < writing.keys.count { line(index + 1).wrappedValue = true } else { keep() }
                    }
            }
        }
        .padding(CGFloat(Tokens.Spacing.step8))
        .frame(width: max(writing.frame.width * scale, Tokens.Size.inlineFieldMinWidth * 2))
        .plate(\.lane)
        .offset(x: origin.x + writing.frame.minX * scale - Tokens.Spacing.step8, y: origin.y + writing.frame.minY * scale - Tokens.Spacing.step8)
        .onAppear { line0 = true }
        .onExitCommand { self.writing = nil }
        .onChange(of: line0 || line1 || line2) { _, now in
            Task { @MainActor in if !(line0 || line1 || line2), self.writing == writing { keep() } }
            _ = now
        }
    }

    private func line(_ index: Int) -> FocusState<Bool>.Binding {
        switch index {
        case 0: $line0
        case 1: $line1
        default: $line2
        }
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
